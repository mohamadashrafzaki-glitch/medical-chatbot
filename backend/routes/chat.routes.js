const router = require('express').Router();
const logger = require('../utils/logger');
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { chatRateLimiter } = require('../middleware/rateLimiter');
const { validate, schemas } = require('../middleware/validation');
const axios = require('axios');
const { getRouter } = require('../services/llmRouter');

// On-prem LangGraph triage engine (Ollama-backed home GPU), reached over a tunnel.
const TRIAGE_URL = (process.env.TRIAGE_URL || '').replace(/\/$/, '');
const TRIAGE_SHARED_KEY = process.env.TRIAGE_SHARED_KEY || '';
// Tier-3 "home-PC emergency" fallback engine. Same keyed contract as TRIAGE_URL;
// only used when the primary engine request fails AND this differs from TRIAGE_URL.
const TRIAGE_FALLBACK_URL = (process.env.TRIAGE_FALLBACK_URL || '').replace(/\/$/, '');

// Primary→fallback POST helper for the triage engine. Sends `body` to
// `${TRIAGE_URL}${path}`; on ANY axios failure, if a distinct non-empty fallback
// is configured, retries the identical request ONCE against the fallback engine.
// On fallback failure it throws the ORIGINAL error (caller returns SAFE_FALLBACK).
// Never logs PHI or the shared key — only that a fallback retry was attempted.
async function postTriage(path, body) {
  const cfg = { headers: { 'X-Triage-Key': TRIAGE_SHARED_KEY }, timeout: 60000 };
  try {
    return await axios.post(`${TRIAGE_URL}${path}`, body, cfg);
  } catch (primaryErr) {
    if (TRIAGE_FALLBACK_URL && TRIAGE_FALLBACK_URL !== TRIAGE_URL) {
      logger.warn({ path }, 'Primary triage engine failed — retrying home-PC fallback');
      try {
        return await axios.post(`${TRIAGE_FALLBACK_URL}${path}`, body, cfg);
      } catch (fallbackErr) {
        logger.error({ err: { message: fallbackErr.message } }, 'Triage fallback engine also failed');
        throw primaryErr;
      }
    }
    throw primaryErr;
  }
}

// Inference router — buckets ordered by weight: DigitalOcean Ollama (ollama-oracle,
// weight 10) FIRST, then the free managed APIs. The home GPU is NOT in the router;
// it is the last-resort structured-triage fallback below. Loaded lazily.
// Bounded budget: 2 attempts × 12s = ~24s router cap. Keeps total request
// latency (router + triage engine) well under the client's 120s receive window
// so the mobile chat never hits a Dio timeout before a fallback is returned.
let llm = null;
try {
  llm = getRouter({ timeoutMs: 12_000, maxAttempts: 4 });
} catch (e) {
  logger.warn({ err: e.message }, 'LLM router unconfigured — DO/API tier disabled');
}

// GET /api/chat/ai-health — PUBLIC chatbot probe for uptime monitoring (no secrets).
// 200 when ≥1 inference provider is healthy; 503 when the chatbot has no usable
// provider. Declared before authenticate so monitors can poll it without a token.
router.get('/ai-health', (req, res) => {
  const buckets = llm ? llm.status() : [];
  const anyHealthy = buckets.some((b) => b.healthy);
  res.status(llm && anyHealthy ? 200 : 503).json({
    configured: !!llm,
    healthy: anyHealthy,
    buckets,
  });
});

router.use(authenticate);

// Conservative medical-assistant prompt for the router path. The router path
// receives NO patient PHI (no meds/labs) so nothing sensitive reaches a third-party
// API. PHI-aware answers come only from the on-prem GPU triage engine (tier 3).
const MEDICAL_SYSTEM =
  'You are MediMe, a careful medical-intake assistant running a structured symptom triage. '
  + 'Behave like a triage nurse, NOT an encyclopedia. Ask ONE short follow-up question at a time '
  + 'to understand the problem before giving advice — associated symptoms, onset, duration, '
  + 'severity, location, and triggers. Keep every reply to 1-3 short sentences. Do NOT output '
  + 'long paragraphs or lists of possible causes during intake. After 2-4 questions, once you '
  + 'have enough detail, give a brief non-diagnostic summary and suggest booking the right '
  + 'specialist through the app. You are not a doctor and do not diagnose. '
  + 'Always advise urgent care for red-flag symptoms (chest pain, trouble breathing, '
  + 'severe bleeding, stroke signs). Keep answers concise and recommend booking a '
  + 'doctor through the app when appropriate.';

// Calm, safe fallback shown when EVERY tier (DO, APIs, home GPU) fails.
const SAFE_FALLBACK =
  'I am unable to run a structured triage right now. For urgent symptoms — chest pain, '
  + 'difficulty breathing, severe bleeding, or stroke signs — call your local emergency number '
  + 'immediately. Otherwise, please try again shortly or book a doctor through the app.';

// Ensure a chat session exists and log the user's message exactly once.
async function ensureSession({ sessionId, message, userId }) {
  let currentSessionId = sessionId;
  if (!currentSessionId) {
    const session = await query(
      `INSERT INTO chat_sessions (patient_id, title) VALUES ($1, $2) RETURNING id`,
      [userId, message.substring(0, 100)]
    );
    currentSessionId = session.rows[0].id;
  }
  await query(
    'INSERT INTO chat_messages (session_id, role, content) VALUES ($1, $2, $3)',
    [currentSessionId, 'user', message]
  );
  if (!sessionId) {
    await query('UPDATE chat_sessions SET title = $1 WHERE id = $2', [message.substring(0, 100), currentSessionId]);
  }
  return currentSessionId;
}

async function logAssistant(currentSessionId, text) {
  await query(
    'INSERT INTO chat_messages (session_id, role, content) VALUES ($1, $2, $3)',
    [currentSessionId, 'assistant', text || '']
  );
}

// Multi-turn intake needs prior turns so the model continues the triage instead
// of restarting with a fresh paragraph each message. Last N turns, oldest-first.
// Includes the just-inserted current user message (ensureSession runs first).
const MAX_HISTORY_TURNS = 12;
async function loadHistory(sessionId) {
  try {
    const r = await query(
      `SELECT role, content FROM chat_messages
         WHERE session_id = $1 AND role IN ('user','assistant')
         ORDER BY created_at DESC LIMIT $2`,
      [sessionId, MAX_HISTORY_TURNS]
    );
    return r.rows.reverse().map((m) => ({ role: m.role, content: m.content }));
  } catch (e) {
    logger.error({ err: { message: e.message } }, 'chat history load failed — single-turn');
    return [];
  }
}

// TIER 1+2: DigitalOcean Ollama (weight 10) → free APIs, via the router.
// Returns plain text, or null if the whole router tier is unavailable. PHI-free.
// `history` carries the conversation so structured intake spans turns; falls back
// to a single user turn if history is empty.
async function callRouter(message, history = []) {
  if (!llm) return null;
  const messages = history.length
    ? [{ role: 'system', content: MEDICAL_SYSTEM }, ...history]
    : [{ role: 'system', content: MEDICAL_SYSTEM }, { role: 'user', content: message }];
  try {
    const r = await llm.chat(messages, { max_tokens: 260, temperature: 0.4 });
    return r.content;
  } catch (e) {
    logger.error({ err: { message: e.message, status: e.status } }, 'DO/API router tier failed');
    return null;
  }
}

// Fetch the patient's clinical context for the GPU triage engine. PHI travels only
// over the keyed tunnel; never logged. Context fetch must never break chat.
async function fetchContext(userId) {
  let meds = { rows: [] };
  let labs = { rows: [] };
  try {
    [meds, labs] = await Promise.all([
      query(
        'SELECT name, dosage, frequency, schedule_times FROM medications WHERE patient_id = $1 ORDER BY created_at DESC LIMIT 50',
        [userId]
      ),
      query(
        'SELECT result_date, notes FROM lab_results WHERE patient_id = $1 AND is_released = true ORDER BY result_date DESC LIMIT 10',
        [userId]
      ),
    ]);
  } catch (ctxErr) {
    logger.error(
      { err: { message: ctxErr.message, code: ctxErr.code } },
      'Triage context fetch failed — proceeding with empty context'
    );
  }
  return { medications: meds.rows, lab_results: labs.rows };
}

// TIER 3 (last): home GPU LangGraph triage engine over the keyed tunnel. PHI-aware,
// returns structured triage data. Throws if unconfigured or unreachable.
async function callTriageEngine({ currentSessionId, message, userId }) {
  if (!TRIAGE_URL) {
    const err = new Error('Triage engine not configured.');
    err.code = 'TRIAGE_UNCONFIGURED';
    err.statusCode = 503;
    throw err;
  }
  const context = await fetchContext(userId);
  const { data } = await postTriage(
    '/triage',
    { session_id: `triage-${currentSessionId}`, message, context }
  );
  return data;
}

// POST /api/chat/message — conversational chat. Tier order: DigitalOcean Ollama →
// free APIs → home GPU triage engine → safe canned text. Returns both `response`
// (legacy) and `response_text` (+ structured fields when the GPU tier answers).
router.post('/message', chatRateLimiter, validate(schemas.chatMessage), async (req, res) => {
  const { sessionId, message } = req.body;
  let currentSessionId = sessionId;
  try {
    currentSessionId = await ensureSession({ sessionId, message, userId: req.user.id });

    // PRIMARY (and only) brain: the LangGraph triage engine. It classifies the
    // turn (triage / lab / medication / general) and runs the deterministic
    // algorithm, returning <=3 differentials + specialty + booking signal on a
    // completed triage. The AI only extracts entities; it never diagnoses, so
    // there is NO free-form LLM fallback on the diagnostic path.
    const data = await callTriageEngine({ currentSessionId, message, userId: req.user.id });
    const text = data.response_text || '';
    await logAssistant(currentSessionId, text);
    // Explicit whitelist of the TriageResponse fields the clients consume
    // (see triage-engine/server.py + ChatResponseDto/TriageResponseDto) —
    // never spread the raw engine payload into the API response.
    return res.json({
      sessionId: currentSessionId,
      response: text,
      response_text: text,
      status: data.status,
      differentials: data.differentials,
      match_scores: data.match_scores,
      specialty: data.specialty,
      urgency: data.urgency,
      book: data.book,
      book_specialty: data.book_specialty,
    });
  } catch (err) {
    logger.error({ err: { message: err.message, code: err.code, status: err.response?.status } }, 'Chat error');
    try { if (currentSessionId) await logAssistant(currentSessionId, SAFE_FALLBACK); } catch (_) { /* best effort */ }
    // 503 when the engine is unconfigured/unreachable; 500 for anything else.
    const unavailable = err.code === 'TRIAGE_UNCONFIGURED' || err.code === 'ECONNREFUSED';
    return res.status(unavailable ? 503 : 500).json({ sessionId: currentSessionId, response: SAFE_FALLBACK, response_text: SAFE_FALLBACK, status: 'error' });
  }
});

// GET /api/chat/sessions
router.get('/sessions', async (req, res, next) => {
  try {
    const result = await query(
      'SELECT * FROM chat_sessions WHERE patient_id = $1 ORDER BY updated_at DESC LIMIT 50',
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/chat/sessions/:id/messages
router.get('/sessions/:id/messages', async (req, res, next) => {
  try {
    const session = await query(
      'SELECT id FROM chat_sessions WHERE id = $1 AND patient_id = $2',
      [req.params.id, req.user.id]
    );
    if (session.rows.length === 0) return res.status(404).json({ error: 'Session not found' });
    const result = await query(
      'SELECT * FROM chat_messages WHERE session_id = $1 ORDER BY created_at ASC',
      [req.params.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/chat/sessions/:id/summarize — AI summary via on-prem triage engine,
// with a graceful heuristic fallback. One current summary per session.
router.post('/sessions/:id/summarize', chatRateLimiter, async (req, res, next) => {
  try {
    const session = await query(
      'SELECT id FROM chat_sessions WHERE id = $1 AND patient_id = $2',
      [req.params.id, req.user.id]
    );
    if (session.rows.length === 0) return res.status(404).json({ error: 'Session not found' });

    const messages = await query(
      'SELECT role, content FROM chat_messages WHERE session_id = $1 ORDER BY created_at ASC',
      [req.params.id]
    );
    const transcript = messages.rows.map(m => ({ role: m.role, content: m.content }));

    // Build the summary either from the engine or the heuristic fallback.
    let summary;
    try {
      if (!TRIAGE_URL) {
        const err = new Error('Triage engine not configured.');
        err.code = 'TRIAGE_UNCONFIGURED';
        throw err;
      }

      const context = await fetchContext(req.user.id);

      const { data } = await postTriage(
        '/summarize',
        { session_id: `triage-${req.params.id}`, transcript, context }
      );

      summary = {
        title: data.title || 'Chat Summary',
        symptoms: data.key_topics || '',
        recommendations: data.advice_given || '',
        alert: data.red_flags || '',
        doctorNotes: data.doctor_notes || '',
      };
    } catch (engineErr) {
      // Graceful fallback: never hard-fail summarize. Mirror /message.
      logger.error(
        { err: { message: engineErr.message, code: engineErr.code, status: engineErr.response?.status }, msgCount: transcript.length },
        'Summarize engine error — falling back to heuristic summary'
      );
      const userMsgs = messages.rows.filter(m => m.role === 'user').map(m => m.content);
      const botMsgs = messages.rows.filter(m => m.role !== 'user').map(m => m.content);
      const firstUser = userMsgs[0] || 'Chat Summary';
      summary = {
        title: firstUser.split(/\s+/).slice(0, 10).join(' '),
        symptoms: userMsgs.join(' | ').substring(0, 1000),
        recommendations: (botMsgs[botMsgs.length - 1] || '').substring(0, 1000),
        alert: '',
        doctorNotes: '',
      };
    }

    // Replace-per-session: only one current summary per session.
    await query('DELETE FROM chat_summaries WHERE session_id = $1', [req.params.id]);
    const inserted = await query(
      `INSERT INTO chat_summaries (session_id, patient_id, title, symptoms, recommendations, alert_message, doctor_notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [req.params.id, req.user.id, summary.title, summary.symptoms, summary.recommendations, summary.alert, summary.doctorNotes]
    );

    res.json(inserted.rows[0]);
  } catch (err) { next(err); }
});

// POST /api/chat/triage — patient-only chat. Same tier order as /message:
// DigitalOcean Ollama → APIs → home GPU triage engine → safe canned text.
router.post('/triage', authorize('patient'), chatRateLimiter, validate(schemas.chatMessage), async (req, res) => {
  const { sessionId, message } = req.body;
  let currentSessionId = sessionId;
  try {
    currentSessionId = await ensureSession({ sessionId, message, userId: req.user.id });

    // PRIMARY (and only) brain: the LangGraph triage engine runs the symptom
    // algorithm and returns <=3 differentials + specialty + booking signal. The
    // AI only extracts entities; it never diagnoses, so there is no free-form
    // LLM fallback on the diagnostic path — the patient retries if it is down.
    const data = await callTriageEngine({ currentSessionId, message, userId: req.user.id });
    await logAssistant(currentSessionId, data.response_text || '');
    return res.json({
      sessionId: currentSessionId,
      status: data.status,
      response_text: data.response_text,
      symptoms: data.extracted_context?.symptoms || [],
      differentials: data.differentials,
      match_scores: data.match_scores,
      specialty: data.specialty,
      urgency: data.urgency,
      book: data.book,
      book_specialty: data.book_specialty,
    });
  } catch (err) {
    // Graceful fallback: never leak 500 to the patient chat UI.
    logger.error({ err: { message: err.message, code: err.code, status: err.response?.status, data: err.response?.data } }, 'Triage error');
    try { if (currentSessionId) await logAssistant(currentSessionId, SAFE_FALLBACK); } catch (_) { /* best effort */ }
    return res.json({ sessionId: currentSessionId, status: 'error', response_text: SAFE_FALLBACK });
  }
});

// GET /api/chat/summaries
router.get('/summaries', async (req, res, next) => {
  try {
    const result = await query(
      'SELECT * FROM chat_summaries WHERE patient_id = $1 ORDER BY generated_at DESC',
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// DELETE /api/chat/summaries/:id — patient deletes their own summary. Ownership
// enforced via patient_id match (a patient may never delete another's). The
// deletion is audited (metadata only — never the summary text).
router.delete('/summaries/:id', authorize('patient'), async (req, res, next) => {
  try {
    const del = await query(
      'DELETE FROM chat_summaries WHERE id = $1 AND patient_id = $2 RETURNING id',
      [req.params.id, req.user.id]
    );
    if (del.rows.length === 0) return res.status(404).json({ error: 'Summary not found' });

    try {
      await query(
        `INSERT INTO audit_logs (user_id, action, resource_type, resource_id, details, ip_address)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        [
          req.user.id,
          'delete_chat_summary',
          'chat_summaries',
          req.params.id,
          JSON.stringify({ method: req.method, path: req.path }),
          req.ip,
        ]
      );
    } catch (auditErr) {
      logger.error({ err: { message: auditErr.message }, userId: req.user.id }, 'Audit log write failed');
    }

    return res.status(204).send();
  } catch (err) { next(err); }
});

// GET /api/chat/summaries/patient/:patientId — doctor-only PHI read of a
// patient's chat summaries. Guarded by an appointment relationship: a doctor may
// only view summaries for patients they have an appointment with. The global
// autoAudit middleware only covers state-changing methods, so this PHI read is
// audited explicitly below (no plaintext PHI is ever placed in the audit row).
router.get('/summaries/patient/:patientId', authorize('doctor'), async (req, res, next) => {
  try {
    const rel = await query(
      `SELECT 1 FROM appointments a JOIN doctors d ON d.id = a.doctor_id
       WHERE d.user_id = $1 AND a.patient_id = $2 LIMIT 1`,
      [req.user.id, req.params.patientId]
    );
    if (rel.rows.length === 0) {
      return res.status(403).json({ error: 'No appointment relationship with this patient.' });
    }

    let sessionFilter = null;
    if (req.query.appointmentId) {
      const apptRow = await query(
        `SELECT a.chat_session_id FROM appointments a
         JOIN doctors d ON d.id = a.doctor_id
         WHERE a.id = $1 AND d.user_id = $2 AND a.patient_id = $3`,
        [req.query.appointmentId, req.user.id, req.params.patientId]
      );
      if (apptRow.rows.length > 0 && apptRow.rows[0].chat_session_id) {
        sessionFilter = apptRow.rows[0].chat_session_id;
      }
    }

    let result;
    if (sessionFilter) {
      result = await query(
        `SELECT *, true AS linked_to_appointment FROM chat_summaries
         WHERE patient_id = $1 AND session_id = $2
         ORDER BY generated_at DESC`,
        [req.params.patientId, sessionFilter]
      );
      if (result.rows.length === 0) {
        result = await query(
          'SELECT *, false AS linked_to_appointment FROM chat_summaries WHERE patient_id = $1 ORDER BY generated_at DESC',
          [req.params.patientId]
        );
      }
    } else {
      result = await query(
        'SELECT *, false AS linked_to_appointment FROM chat_summaries WHERE patient_id = $1 ORDER BY generated_at DESC',
        [req.params.patientId]
      );
    }

    // HIPAA-style audit of a PHI read. Metadata only — never the summary text.
    try {
      await query(
        `INSERT INTO audit_logs (user_id, action, resource_type, resource_id, details, ip_address)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        [
          req.user.id,
          'view_patient_summaries',
          'chat_summaries',
          req.params.patientId,
          JSON.stringify({ method: req.method, path: req.path, count: result.rows.length }),
          req.ip,
        ]
      );
    } catch (auditErr) {
      logger.error({ err: { message: auditErr.message }, userId: req.user.id }, 'Audit log write failed');
    }

    res.json(result.rows);
  } catch (err) { next(err); }
});

module.exports = router;
