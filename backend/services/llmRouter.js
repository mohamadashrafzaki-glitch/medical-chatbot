'use strict';

/**
 * LLMRouter — free-tier load balancer + key rotator across OpenAI-compatible
 * providers (Groq, Cerebras, Google Gemini, SambaNova) with an optional
 * self-hosted Ollama overflow tier.
 *
 * Design goals:
 *  - Aggregate RPM/TPM = sum of every provider × every key bucket.
 *  - Gracefully absorb 429 (and 5xx) by cooling down the offending bucket and
 *    failing over to the next healthy one — the caller never sees a 429 until
 *    EVERY bucket is exhausted.
 *  - Single normalized interface regardless of upstream provider.
 *
 * No external deps. Requires Node >= 18 (global fetch + AbortController).
 */

// ---------------------------------------------------------------------------
// Provider catalogue — all OpenAI Chat Completions compatible.
// Keys come from env as comma-separated lists so you can stack multiple free
// accounts per provider. A blank/missing key list disables that provider.
// ---------------------------------------------------------------------------

const splitKeys = (raw) =>
  (raw || '')
    .split(',')
    .map((k) => k.trim())
    .filter(Boolean);

// Normalize an Ollama base URL to its OpenAI-compatible chat endpoint.
const ollamaUrl = (base) =>
  base ? `${base.replace(/\/$/, '')}/v1/chat/completions` : '';

// Parse a numeric env var with a fallback (lets you reorder tiers without code).
const numEnv = (raw, fallback) => {
  const n = Number(raw);
  return Number.isFinite(n) ? n : fallback;
};

/**
 * weight  — higher = preferred when multiple providers are healthy.
 * models  — [primary, ...fallbacks]; first that the provider accepts wins.
 * cooldownMs — default cooldown applied on 429 when no Retry-After header.
 */
function buildProviders(env) {
  const catalogue = [
    {
      name: 'cerebras',
      baseUrl: 'https://api.cerebras.ai/v1/chat/completions',
      keys: splitKeys(env.CEREBRAS_API_KEYS),
      // This account exposes gpt-oss-120b + zai-glm-4.7 (no llama). Verified live.
      models: ['gpt-oss-120b', 'zai-glm-4.7'],
      weight: 5, // ~1M tokens/day, ~1000+ TPS — cheapest + fastest, prefer first
      cooldownMs: 30_000,
    },
    {
      name: 'groq',
      baseUrl: 'https://api.groq.com/openai/v1/chat/completions',
      keys: splitKeys(env.GROQ_API_KEYS),
      models: ['llama-3.3-70b-versatile', 'llama-3.1-8b-instant'],
      weight: 4, // ~500 TPS, generous per-model RPM
      cooldownMs: 30_000,
    },
    {
      name: 'sambanova',
      baseUrl: 'https://api.sambanova.ai/v1/chat/completions',
      keys: splitKeys(env.SAMBANOVA_API_KEYS),
      models: ['Meta-Llama-3.3-70B-Instruct', 'Meta-Llama-3.1-8B-Instruct'],
      weight: 3,
      cooldownMs: 30_000,
    },
    {
      name: 'google',
      // Gemini's OpenAI-compatibility shim.
      baseUrl:
        'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions',
      // Only an explicit GOOGLE_AI_API_KEYS enables this bucket. The legacy
      // GEMINI_API_KEY is NOT auto-loaded (verified invalid: "API Key not found").
      keys: splitKeys(env.GOOGLE_AI_API_KEYS),
      models: ['gemini-2.0-flash', 'gemini-1.5-flash'],
      weight: 2, // 15 RPM cap per key — low, keep as spillover
      cooldownMs: 60_000,
    },
    {
      name: 'openrouter',
      baseUrl: 'https://openrouter.ai/api/v1/chat/completions',
      keys: splitKeys(env.OPENROUTER_API_KEYS),
      models: ['meta-llama/llama-3.3-70b-instruct:free'],
      weight: 1,
      cooldownMs: 45_000,
    },
    {
      // PRIMARY — Oracle ARM VM running Ollama. PHI stays on our own infra
      // (HIPAA-aligned: patient data never leaves to a third-party API unless
      // this tier is saturated). Always-on, free. Highest weight = tried first.
      // Ollama exposes an OpenAI-compatible endpoint at /v1/chat/completions.
      name: 'ollama-oracle',
      baseUrl: ollamaUrl(env.OLLAMA_ORACLE_URL),
      keys: env.OLLAMA_ORACLE_URL ? ['ollama'] : [], // dummy key; Ollama ignores auth
      models: [env.OLLAMA_ORACLE_MODEL || env.OLLAMA_MODEL || 'llama3.1:8b'],
      weight: numEnv(env.OLLAMA_ORACLE_WEIGHT, 10), // main tier
      cooldownMs: 8_000, // recover fast; it's our own box
    },
    {
      // LAST RESORT — local RTX 4060 (home PC) exposed via Cloudflare Tunnel.
      // GPU-fast but the home box isn't 24/7-grade, so it sits BELOW the APIs:
      // only used when Oracle AND every managed API are cooling down.
      name: 'ollama-local',
      baseUrl: ollamaUrl(env.OLLAMA_LOCAL_URL || env.OLLAMA_BASE_URL),
      keys: (env.OLLAMA_LOCAL_URL || env.OLLAMA_BASE_URL) ? ['ollama'] : [],
      models: [env.OLLAMA_LOCAL_MODEL || env.OLLAMA_MODEL || 'llama3.1:8b'],
      weight: numEnv(env.OLLAMA_LOCAL_WEIGHT, 0), // below openrouter (1) = truly last
      cooldownMs: 15_000,
    },
  ];

  // Expand each (provider, key) pair into an independent bucket.
  const buckets = [];
  for (const p of catalogue) {
    if (!p.baseUrl || p.keys.length === 0) continue;
    p.keys.forEach((key, idx) => {
      buckets.push({
        id: `${p.name}#${idx}`,
        provider: p.name,
        baseUrl: p.baseUrl,
        apiKey: key,
        models: p.models,
        weight: p.weight,
        cooldownMs: p.cooldownMs,
        cooldownUntil: 0, // epoch ms; 0 = healthy
        fails: 0,
      });
    });
  }
  return buckets;
}

// ---------------------------------------------------------------------------
// Router
// ---------------------------------------------------------------------------

class LLMRouter {
  /**
   * @param {object} [opts]
   * @param {object} [opts.env]          - defaults to process.env
   * @param {number} [opts.timeoutMs]    - per-request timeout (default 30s)
   * @param {number} [opts.maxAttempts]  - max bucket attempts per call (default 6)
   */
  constructor(opts = {}) {
    this.env = opts.env || process.env;
    this.timeoutMs = opts.timeoutMs ?? 30_000;
    this.maxAttempts = opts.maxAttempts ?? 6;
    this.buckets = buildProviders(this.env);
    if (this.buckets.length === 0) {
      // Fail loud at startup, not silently at request time.
      throw new Error(
        'LLMRouter: no providers configured. Set at least one *_API_KEYS env var.'
      );
    }
  }

  /** Buckets that are not currently cooling down, sorted by weight then least-failed. */
  _healthy(now) {
    return this.buckets
      .filter((b) => b.cooldownUntil <= now)
      .sort((a, b) => b.weight - a.weight || a.fails - b.fails);
  }

  _cooldown(bucket, ms, now) {
    bucket.cooldownUntil = now + ms;
    bucket.fails += 1;
  }

  /**
   * Core entry point. OpenAI-shaped messages in, normalized result out.
   *
   * @param {Array<{role:string, content:string}>} messages
   * @param {object} [params] - temperature, max_tokens, top_p, etc.
   * @returns {Promise<{content:string, provider:string, model:string, raw:object}>}
   */
  async chat(messages, params = {}) {
    const errors = [];
    let attempts = 0;

    while (attempts < this.maxAttempts) {
      const now = Date.now();
      const pool = this._healthy(now);

      if (pool.length === 0) {
        // Everyone is cooling down — wait for the soonest to recover.
        const soonest = Math.min(...this.buckets.map((b) => b.cooldownUntil));
        const wait = Math.max(0, soonest - now);
        if (wait === 0 || wait > 5_000) break; // don't block the event loop too long
        await sleep(wait + jitter(250));
        continue;
      }

      const bucket = pool[0];

      // Concurrent chat() calls share these buckets, so an interleaved await may
      // have cooled this bucket between selection and dispatch — re-check now.
      if (bucket.cooldownUntil > Date.now()) continue;

      attempts += 1;

      try {
        const result = await this._call(bucket, messages, params);
        bucket.fails = 0; // success resets the streak
        return result;
      } catch (err) {
        const status = err.status || 0;
        errors.push(`${bucket.id}: ${err.message}`);

        if (status === 429) {
          this._cooldown(bucket, err.retryAfterMs || bucket.cooldownMs, now);
          continue; // rotate — absorbed
        }
        if (status >= 500 || status === 0) {
          // server error / network / timeout — cooldown MUST outlast the per-call
          // timeout, else a slow bucket (e.g. CPU Ollama > timeoutMs) un-cools
          // before the next attempt and gets re-picked, starving healthy buckets.
          this._cooldown(bucket, 30_000, now);
          continue;
        }
        if (status === 401 || status === 403) {
          // bad key — quarantine it for a long time, keep going
          this._cooldown(bucket, 10 * 60_000, now);
          continue;
        }
        // 400 / 404 etc. are caller errors (bad model/payload). Don't mask them.
        throw err;
      }
    }

    const e = new Error(
      `LLMRouter: all providers exhausted after ${attempts} attempts. ${errors.join(' | ')}`
    );
    e.status = 503;
    throw e;
  }

  /** Single upstream call with model fallback + timeout. */
  async _call(bucket, messages, params) {
    let lastErr;
    for (const model of bucket.models) {
      const ctrl = new AbortController();
      const timer = setTimeout(() => ctrl.abort(), this.timeoutMs);
      try {
        const res = await fetch(bucket.baseUrl, {
          method: 'POST',
          signal: ctrl.signal,
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${bucket.apiKey}`,
          },
          body: JSON.stringify({
            model,
            messages,
            stream: false,
            temperature: params.temperature ?? 0.6,
            max_tokens: params.max_tokens ?? 1024,
            ...stripReserved(params),
          }),
        });

        if (!res.ok) {
          const body = await safeText(res);
          const err = new Error(`HTTP ${res.status} ${body.slice(0, 200)}`);
          err.status = res.status;
          err.retryAfterMs = parseRetryAfter(res.headers.get('retry-after'));
          // 400/404 may just mean "this model name is wrong here" → try next model.
          if ((res.status === 400 || res.status === 404) && model !== bucket.models.at(-1)) {
            lastErr = err;
            continue;
          }
          throw err;
        }

        const json = await res.json();
        const content = json?.choices?.[0]?.message?.content ?? '';
        if (!content.trim()) {
          // Empty body (e.g. a reasoning model that spent its whole token budget
          // on hidden reasoning). Treat as a soft failure so the router rotates
          // to another provider instead of handing the user a blank reply.
          const err = new Error('empty completion');
          err.status = 502;
          throw err;
        }
        return { content, provider: bucket.provider, model, raw: json };
      } catch (err) {
        if (err.name === 'AbortError') {
          const t = new Error(`timeout after ${this.timeoutMs}ms`);
          t.status = 0;
          throw t;
        }
        if (!err.status) {
          // network error
          err.status = 0;
        }
        lastErr = err;
        // network/timeout → bail to router for cooldown+rotate
        if (err.status === 0 || err.status >= 500 || err.status === 429) throw err;
      } finally {
        clearTimeout(timer);
      }
    }
    throw lastErr || new Error('no model produced a response');
  }

  /** Lightweight health snapshot for a /health or /metrics endpoint. */
  status() {
    const now = Date.now();
    return this.buckets.map((b) => ({
      id: b.id,
      provider: b.provider,
      healthy: b.cooldownUntil <= now,
      cooldownMs: Math.max(0, b.cooldownUntil - now),
      fails: b.fails,
    }));
  }
}

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

const RESERVED = new Set(['temperature', 'max_tokens', 'model', 'messages', 'stream']);
const stripReserved = (p) =>
  Object.fromEntries(Object.entries(p).filter(([k]) => !RESERVED.has(k)));

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const jitter = (max) => Math.floor(Math.random() * max);

function parseRetryAfter(h) {
  if (!h) return 0;
  const secs = Number(h);
  if (!Number.isNaN(secs)) return secs * 1000;
  const date = Date.parse(h);
  return Number.isNaN(date) ? 0 : Math.max(0, date - Date.now());
}

async function safeText(res) {
  try {
    return await res.text();
  } catch {
    return '';
  }
}

// Singleton — import { llm } and call llm.chat(...).
let _instance = null;
function getRouter(opts) {
  if (!_instance) _instance = new LLMRouter(opts);
  return _instance;
}

module.exports = { LLMRouter, getRouter };
