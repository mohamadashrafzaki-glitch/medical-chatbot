# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

MediMe is a multi-platform medical management system. The repo is a monorepo with four independently runnable components:

| Component | Stack | Location |
|-----------|-------|----------|
| Backend API | Node.js / Express / PostgreSQL | `backend/` |
| File Service | Python 3.12 / FastAPI | `file-service/` |
| Flutter App | Dart / Flutter BLoC | `medime_app/` |
| Admin Website | Vanilla HTML/CSS/JS | `website/` |

## Commands

### Full stack (Docker)
```bash
cp .env.example .env          # configure secrets first
docker compose up -d --build  # start all services
docker compose logs -f backend # stream logs for one service
docker compose down           # stop
```

Services after startup: API at `http://localhost:3000`, website at `http://localhost:3001`, file-service at `http://localhost:8000`.

### Backend API
```bash
cd backend
npm install
npm run dev        # nodemon hot-reload
npm start          # production
npm test           # jest with coverage
npm run db:init    # apply schema.sql + seed.sql via psql
```

### Python File Service
```bash
cd file-service
pip install -r requirements.txt
uvicorn main:app --reload --port 8000
```

### Flutter App
```bash
cd medime_app
flutter pub get
flutter run                    # default device
flutter run -d chrome          # web
flutter test                   # all tests
flutter test test/path/to_test.dart  # single test
flutter gen-l10n               # regenerate localizations
```

## Architecture

### Request Flow
```
Flutter App  ──►  Backend API (:3000)  ──►  PostgreSQL
Admin Website ──►  Nginx (:3001) ──►  Backend API
Backend API ──►  File Service (:8000) ──►  Cloudflare R2
Backend API ──►  Google Gemini 2.0 Flash (DoctorBot)
Backend API ──►  Firebase FCM (push notifications)
```

### Backend — `backend/`
- **Entry:** `server.js` — Express + Socket.IO + Helmet/HPP/compression + graceful shutdown
- **Config:** `config/db.js` (pg Pool), `config/jwt.js`
- **Middleware chain:** `middleware/auth.js` (JWT verify) → `middleware/rbac.js` (role check) → route handler; plus `middleware/audit.js`, `middleware/rateLimiter.js`, `middleware/validation.js`, `middleware/errorHandler.js`
- **Routes:** 14 modules in `routes/` — each exports an Express Router and is mounted at `/api/<name>` in `server.js`
- **Admin init:** `utils/initAdmin.js` runs at startup and auto-provisions the superadmin from `ADMIN_EMAIL` / `ADMIN_PASSWORD` env vars
- **Real-time:** Socket.IO emits `new_notification` and `refill_update` events consumed by the admin website and Flutter app

### Auth flow
JWT access token (short-lived) + refresh token stored SHA-256 hashed in the DB. Account locks after 5 failed logins. All routes require `authenticateToken` middleware; role gates use `requireRole(...roles)`.

### Database — `database/`
`schema.sql` defines 35+ tables and 13 enum types. Sensitive columns use an `_encrypted` suffix (AES-256-CBC encrypted by the application layer). All `updated_at` columns auto-update via triggers.

### File Service — `file-service/main.py`
Three endpoints only: `POST /upload`, `GET /download/{key}`, `DELETE /delete/{key}`. Files are AES-256-CBC encrypted before upload to Cloudflare R2 (S3-compatible). Encrypted IV and original filename are stored in object metadata.

### Flutter App — `medime_app/lib/`
```
core/
  di/          GetIt service locator setup
  network/     Dio client + JWT auto-refresh interceptor
  routing/     GoRouter with ShellRoute (bottom nav)
  theming/     Material theme + color constants
  localization/ EN/AR ARB files + generated L10n
data/
  repositories/ One repository class per domain (auth, appointments, …)
presentation/
  blocs/       AuthBloc, LocaleBloc
  pages/       13 pages (see walkthrough.md for list)
```
State: Flutter BLoC. Navigation: GoRouter. DI: GetIt. Tokens: flutter_secure_storage.

### Admin Website — `website/`
Static HTML. `dashboard/admin.html`, `dashboard/doctor.html`, `dashboard/pharmacy.html`, `dashboard/hospital.html`. All API calls go through `js/api.js`. Premium CRM features (inventory, analytics) are gated behind a subscription check returned from the API.

## Environment Variables

Required in `.env` (copy from `.env.example`):

| Variable | Purpose |
|----------|---------|
| `DB_PASSWORD` | PostgreSQL password |
| `JWT_SECRET` / `JWT_REFRESH_SECRET` | Token signing (use `openssl rand -hex 64`) |
| `GEMINI_API_KEY` | DoctorBot AI |
| `R2_*` | Cloudflare R2 file storage |
| `AES_ENCRYPTION_KEY` | File encryption (use `openssl rand -hex 32`) |
| `ADMIN_EMAIL` / `ADMIN_PASSWORD` | Auto-provisioned superadmin |
| `FIREBASE_*` | FCM push notifications (optional) |
