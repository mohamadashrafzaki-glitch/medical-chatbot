# MediMe Agent Instructions

## Build & Run Commands

```bash
# Full stack (Docker)
cp .env.example .env          # configure secrets first
docker compose up -d --build
docker compose logs -f backend # stream logs
docker compose down

# Backend (local)
cd backend && npm run dev
npm run db:init                # init PostgreSQL schema + seed

# File Service (local)
cd file-service && uvicorn main:app --reload --port 8000

# Triage Engine (local)
cd triage-engine && uvicorn server:app --reload --port 8000

# Flutter App
cd medime_app && flutter run -d chrome
flutter gen-l10n              # after modifying ARB files

# Tests
cd backend && npm test
npm run test:security         # security-specific tests
```

## Architecture

- **5 components**: backend (Node/Express), file-service (Python/FastAPI), triage-engine (Python/LangGraph — DoctorBot brain), medime_app (Flutter), website + website-provider (static HTML)
- **Backend entry**: `server.js` — Express + Socket.IO + middleware chain
- **Routes**: 29 modules in `routes/` mounted at `/api/<name>` (see `docs/RBAC_MATRIX.md`)
- **Database**: PostgreSQL with AES-256-CBC encryption on columns ending in `_encrypted`; migrations up to `041_login_approvals.sql`
- **Real-time**: Socket.IO emits `new_notification`, `refill_update`, `login_approval_requested`
- **DoctorBot**: backend proxies to triage-engine (`TRIAGE_URL`) — LangGraph state machine, deterministic diagnosis (≤3), Ollama for extraction only. NOT a cloud LLM.

## Critical Rules

1. **Conditional deploy** — post-task: commit + push changed files to GitHub main. Full SSH/APK/iOS deploy ONLY when change touches `website/` or `backend/`, or when explicitly asked. Never localhost in production.
2. **Security**: AES-256-CBC for all patient data/files; never log PII plaintext
3. **RBAC**: Use `authorize(...roles)` middleware; all API mutations need audit logging
4. **Design**: Use Figma translations, no external UI libs unless already in dependencies

## Environment Required

```
DB_PASSWORD, JWT_SECRET, JWT_REFRESH_SECRET, AES_ENCRYPTION_KEY,
R2_*, ADMIN_EMAIL, ADMIN_PASSWORD, FIREBASE_*

# LLM router (free-tier rotation — see backend/services/llmRouter.js):
GOOGLE_AI_API_KEYS, CEREBRAS_API_KEY, GROQ_API_KEY, SAMBANOVA_API_KEY, OPENROUTER_API_KEY
# NOTE: legacy GEMINI_API_KEY is NOT used (verified invalid). Triage engine uses local Ollama.
```

## Graphify

Knowledge graph EXISTS at `graphify-out/`. Read `graphify-out/GRAPH_REPORT.md` before reading source
files or grepping. Use `graphify query "<question>"` for cross-module questions. Run `graphify update .`
after code changes (AST-only, no API cost).

## Ignore

- Do not modify `.github/workflows/` unless instructed (Actions billing inactive — deploy via SSH)
- Web portals are served by Nginx in Docker on the DO server (not Firebase Hosting)
