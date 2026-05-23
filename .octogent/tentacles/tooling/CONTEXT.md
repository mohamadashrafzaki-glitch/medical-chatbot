# Tooling

Developer tooling layer: 21st-SDK agent definitions, a Next.js agent chat scaffold, AES key-rotation scripts, Octogent worker-var generator, and monorepo workspace config.

## Scope

### Agent definitions (`agents/`)
- `agents/agent.ts` — baseline 21st-SDK agent: `claude-sonnet-4-6`, system prompt "You are a MediMe assistant. You help with medical platform operations and patient data validation.", single `validatePatientId` tool (UUID v4 validator, Zod-validated). Acts as the scaffold/template for all project agents.
- `agents/medime-code-reviewer/index.ts` — MediMe-specific code-reviewer agent: same SDK, adds a `webSearch` stub tool, system prompt targeting performance bugs, syntax loops, and UI regressions across the MediMe ecosystem.
- Both agents are exported as `default` and consumed by the 21st-SDK runtime (`@21st-sdk/agent`).

### Next.js agent chat scaffold (`app/`)
- `app/api/an-token/route.ts` — Next.js Route Handler that mints 21st-SDK tokens via `createTokenHandler`; reads `API_KEY_21ST` from env. Single `POST` export.
- `app/page.tsx` — Client component: `createAgentChat` wired to the `agent` definition and `/api/an-token`; renders `<AgentChat>` from `@21st-sdk/nextjs` with full chat UX (send, stop, error). This is a thin Next.js wrapper for interacting with agents in the browser — not part of the MediMe production web stack.

### Key rotation — R2 files (`scripts/`, `file-service/KEY_ROTATION.md`)
- `scripts/rotate_keys.py` — Python CLI: re-encrypts all Cloudflare R2 objects from old AES-256-CBC key to new one. Reads plaintext manifest (one R2 key per line), decrypts with `OLD_AES`, re-encrypts with `NEW_AES`, writes fresh IV + HMAC-SHA256 (`NEW_HMAC`) back to R2 metadata. Exits 1 on any failure so env vars are never rotated on partial run. **Note:** known bug — `hmac.new(...)` call is invalid Python 3.12 (`hmac.HMAC(...)` required). See todo.
- `scripts/rotate_aes_key.js` — Node.js alternative for the same R2 file AES rotation. Relationship to `rotate_keys.py` unclear — verify whether parallel, successor, or superseded.
- **`scripts/deploy.sh`** — SSH-side deploy entrypoint. Owned by **infrastructure** tentacle, not this one. Do not modify without coordinating there.
- **`docs/aes-key-rotation.md`** — DB column encryption rotation runbook (uses `backend/scripts/rotate-aes-key.js` and `AES_ENCRYPTION_KEY_OLD` fallback). Distinct from R2 file rotation. Owned by **backend-api** tentacle.
- `file-service/KEY_ROTATION.md` — Step-by-step operator runbook for key rotation. References `rotate_keys.py`. See also `file-service` tentacle — the actual R2 decrypt/re-encrypt logic lives in `file-service/main.py`.

### Worker variable generator (`gen-worker-vars.js`)
- Generates JSON context blobs for the eight `file-service` swarm workers (indices 0–7). Each blob contains tentacle metadata, the worker's task description, Git branch name (`octogent/file-service-swarm-<N>`), API port, commit guidance, and parent-channel messaging snippets. Consumed by `octogent` when spawning isolated worktree agents: `node gen-worker-vars.js <0-7>`.

### Monorepo workspace config
- `pnpm-workspace.yaml` — pnpm workspace root; sets `allowBuilds: sharp: true` to permit the `sharp` native binary during install.
- `pnpm-lock.yaml` — lockfile generated from the workspace root.

## Key Decisions
- **21st-SDK** (`@21st-sdk/agent`, `@21st-sdk/nextjs`) is used for all agent definitions. Agents are TypeScript-first, Zod-validated, and model-agnostic at the SDK level — model is set per-agent via the `model` field.
- **Token endpoint isolation**: the `app/api/an-token` route keeps `API_KEY_21ST` server-side; the client page never sees the raw key.
- **Key rotation is zero-downtime per object**: `rotate_keys.py` fails fast on any error and exits non-zero so the operator knows which objects need a retry before updating the env var.
- **Worker vars are generated, not committed**: `gen-worker-vars.js` is a codegen step called by the Octogent orchestrator — output is piped directly to the spawned agent process, not stored on disk.
- **pnpm workspace root** manages JS/TS tooling dependencies separately from the `backend/` (npm) and `medime_app/` (pub) dependency trees.

## Conventions
- Agent files export a single `default` using `agent({...})` from `@21st-sdk/agent`.
- All agent tools define `inputSchema` with Zod and return `{ content: [{ type: "text", text: string }] }`.
- `rotate_keys.py` requires all seven env vars or exits 1 immediately — never runs with partial config.
- `gen-worker-vars.js` writes JSON to stdout only (`process.stdout.write`); diagnostic errors go to stderr.
- The `app/` scaffold is independent of the main `website/` and `website-provider/` portals — it has its own Next.js runtime and is not deployed to `medime.dev`.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:typescript-reviewer`
- `ecc:python-review`
- `ecc:security-review`
<!-- octogent:suggested-skills:end -->
