# Tooling

Developer tooling layer: 21st-SDK agent definitions, a Next.js agent chat scaffold, AES key-rotation scripts, Octogent worker-var generator, and monorepo workspace config.

## Scope

### Agent definitions (`agents/`)
- `agents/agent.ts` â€” baseline 21st-SDK agent: `claude-sonnet-4-6`, system prompt "You are a MediMe assistant. You help with medical platform operations and patient data validation.", single `validatePatientId` tool (UUID v4 validator, Zod-validated). Acts as the scaffold/template for all project agents.
- Only one agent file exists; `medime-code-reviewer/index.ts` has been removed.
- Agent files export a single `default` using `agent({...})` from `@21st-sdk/agent`.

### Next.js agent chat scaffold (`app/`)
- `app/api/an-token/route.ts` â€” Next.js Route Handler that mints 21st-SDK tokens via `createTokenHandler`; reads `API_KEY_21ST` from env. Single `POST` export.
- `app/page.tsx` â€” Client component: `createAgentChat` wired to the `agent` definition and `/api/an-token`; renders `<AgentChat>` from `@21st-sdk/nextjs` with full chat UX (send, stop, error). This is a thin Next.js wrapper for interacting with agents in the browser â€” not part of the MediMe production web stack.

### Key rotation â€” R2 files (`scripts/`, `file-service/KEY_ROTATION.md`)
- `scripts/rotate_aes_key.js` â€” Node.js CLI for R2 file AES rotation. Re-encrypts all Cloudflare R2 objects from old key to new. Covered by `backend/__tests__/scripts/rotate_aes_key.test.js`.
- `scripts/setup-hooks.sh` â€” shell script to configure git hooks for the monorepo.
- **`scripts/deploy.sh`** â€” SSH-side deploy entrypoint. Owned by **infrastructure** tentacle, not this one. Do not modify without coordinating there.
- **`docs/aes-key-rotation.md`** â€” DB column encryption rotation runbook (uses `backend/scripts/rotate-aes-key.js` and `AES_ENCRYPTION_KEY_OLD` fallback). Distinct from R2 file rotation. Owned by **backend-api** tentacle.
- `file-service/KEY_ROTATION.md` â€” Step-by-step operator runbook for key rotation. References `rotate_keys.py`. See also `file-service` tentacle â€” the actual R2 decrypt/re-encrypt logic lives in `file-service/main.py`.

### Worker variable generator (`gen-worker-vars.js`)
- Generates JSON context blobs for the eight `file-service` swarm workers (indices 0â€“7). Each blob contains tentacle metadata, the worker's task description, Git branch name (`octogent/file-service-swarm-<N>`), API port, commit guidance, and parent-channel messaging snippets. Consumed by `octogent` when spawning isolated worktree agents: `node gen-worker-vars.js <0-7>`.

### Monorepo workspace config
- `pnpm-workspace.yaml` â€” pnpm workspace root; sets `allowBuilds: sharp: true` to permit the `sharp` native binary during install.
- `pnpm-lock.yaml` â€” lockfile generated from the workspace root.

## Key Decisions
- **21st-SDK** (`@21st-sdk/agent`, `@21st-sdk/nextjs`) is used for all agent definitions. Agents are TypeScript-first, Zod-validated, and model-agnostic at the SDK level â€” model is set per-agent via the `model` field.
- **Token endpoint isolation**: the `app/api/an-token` route keeps `API_KEY_21ST` server-side; the client page never sees the raw key.
- **Key rotation is zero-downtime per object**: `rotate_keys.py` fails fast on any error and exits non-zero so the operator knows which objects need a retry before updating the env var.
- **Worker vars are generated, not committed**: `gen-worker-vars.js` is a codegen step called by the Octogent orchestrator â€” output is piped directly to the spawned agent process, not stored on disk.
- **pnpm workspace root** manages JS/TS tooling dependencies separately from the `backend/` (npm) and `medime_app/` (pub) dependency trees.

## Conventions
- Agent files export a single `default` using `agent({...})` from `@21st-sdk/agent`.
- All agent tools define `inputSchema` with Zod and return `{ content: [{ type: "text", text: string }] }`.
- `rotate_keys.py` requires all seven env vars or exits 1 immediately â€” never runs with partial config.
- `gen-worker-vars.js` writes JSON to stdout only (`process.stdout.write`); diagnostic errors go to stderr.
- The `app/` scaffold is independent of the main `website/` and `website-provider/` portals â€” it has its own Next.js runtime and is not deployed to `medime.dev`.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:code-review`
- `ecc:python-patterns`
- `ecc:security-review`
- `ecc:api-design`
- `ecc:mcp-server-patterns`
- `superpowers:writing-skills`
<!-- octogent:suggested-skills:end -->
