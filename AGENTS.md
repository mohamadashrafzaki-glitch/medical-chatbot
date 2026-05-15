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

# Flutter App
cd medime_app && flutter run -d chrome
flutter gen-l10n              # after modifying ARB files

# Tests
cd backend && npm test
npm run test:security         # security-specific tests
```

## Architecture

- **4 components**: backend (Node/Express), file-service (Python/FastAPI), medime_app (Flutter), website (static HTML)
- **Backend entry**: `server.js` - Express + Socket.IO + middleware chain
- **Routes**: 14 modules in `routes/` mounted at `/api/<name>`
- **Database**: PostgreSQL with AES-256-CBC encryption on columns ending in `_encrypted`
- **Real-time**: Socket.IO emits `new_notification`, `refill_update`

## Critical Rules

1. **Always deploy** after changes - APK + API + server, never localhost
2. **Security**: AES-256-CBC for all patient data/files; never log PII plaintext
3. **RBAC**: Use `requireRole()` middleware; all API changes need audit logging
4. **Design**: Use Figma translations, no external UI libs unless already in dependencies

## Environment Required

```
DB_PASSWORD, JWT_SECRET, JWT_REFRESH_SECRET, AES_ENCRYPTION_KEY,
GEMINI_API_KEY, R2_*, ADMIN_EMAIL, ADMIN_PASSWORD, FIREBASE_*
```

## No Graphify

Graphify knowledge graph doesn't exist. Use grep/glob directly.

## Ignore

- Do not modify `.github/workflows/` unless instructed
- Static web targets Firebase Hosting