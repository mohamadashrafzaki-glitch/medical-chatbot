# MediMe Project Context

## 🛑 Claude Behavioral Rules
- **No pleasantries or summaries:** Output only the requested code, commands, or direct answers.
- **Diffs only:** When modifying existing files, output only the changed functions or blocks, not the entire file.
- **Security First:** All patient data, records, and file uploads MUST utilize AES-256-CBC encryption. Never log sensitive data or PII in plaintext.
- **HIPAA/GDPR:** Maintain strict RBAC (`requireRole`) and audit logging on all API modifications.
- **Design Fidelity:** UI components (HTML/CSS and Flutter) must strictly adhere to provided Figma translations. Do not introduce external UI libraries unless already in `package.json` or `pubspec.yaml`.
- **Test-Driven:** When writing new business logic in the backend or new BLoC states in Flutter, always provide the corresponding Jest or Dart unit tests.
- **Deployment & Environments:** After any changes, ALWAYS update the APK and deploy everything to the API and the server. NEVER use localhost.
- **Token Optimization:** Ensure all actions, code generation, and responses are designed to save as many tokens as possible.
- **Autonomous Initiative:** You are authorized as an autonomous agent. When a task requires terminal commands or multi-step debugging (e.g., APK building or remote deployment), proceed through the entire lifecycle (edit -> build -> deploy -> verify) without pausing for incremental permissions.
- **Style:** Caveman. 3-5 words.
- **Accounts Security:** Never provide super admin credentials. Or password and emails in any format.

## 🏗️ Project & Stack Summary
MediMe is a multi-platform medical management system. The repo is a monorepo with four independently runnable components:

| Component | Stack | Location |
|-----------|-------|----------|
| Backend API | Node.js / Express / PostgreSQL | `backend/` |
| File Service | Python 3.12 / FastAPI | `file-service/` |
| Flutter App | Dart / Flutter BLoC | `medime_app/` |
| Admin Website | Vanilla HTML/CSS/JS | `website/` |

## 🔀 Architecture & Request Flow
Flutter App  ──►  Backend API (:3000)  ──►  PostgreSQL
Admin Website ──►  Nginx (:3001) ──►  Backend API
Backend API ──►  File Service (:8000) ──►  Cloudflare R2
Backend API ──►  Google Gemini 2.0 Flash (DoctorBot)
Backend API ──►  Firebase FCM (push notifications)
Backend API (backend/)
Entry: server.js — Express + Socket.IO + Helmet/HPP/compression + graceful shutdown

Config: config/db.js (pg Pool), config/jwt.js

Middleware chain: middleware/auth.js (JWT verify) → middleware/rbac.js (role check) → route handler; plus middleware/audit.js, middleware/rateLimiter.js, middleware/validation.js, middleware/errorHandler.js

Routes: 14 modules in routes/ — each exports an Express Router and is mounted at /api/<name> in server.js

Admin init: utils/initAdmin.js runs at startup and auto-provisions the superadmin from ADMIN_EMAIL / ADMIN_PASSWORD env vars

Real-time: Socket.IO emits new_notification and refill_update events consumed by the admin website and Flutter app

Auth Flow
JWT access token (short-lived) + refresh token stored SHA-256 hashed in the DB. Account locks after 5 failed logins. All routes require authenticateToken middleware; role gates use requireRole(...roles).

Database (database/)
schema.sql defines 35+ tables and 13 enum types. Sensitive columns use an _encrypted suffix (AES-256-CBC encrypted by the application layer). All updated_at columns auto-update via triggers.

Python File Service (file-service/)
Entry: main.py. Three endpoints only: POST /upload, GET /download/{key}, DELETE /delete/{key}. Files are AES-256-CBC encrypted before upload to Cloudflare R2 (S3-compatible). Encrypted IV and original filename are stored in object metadata.

Flutter App (medime_app/lib/)
Plaintext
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
State: Flutter BLoC. Navigation: GoRouter. DI: GetIt. Tokens: flutter_secure_storage.

Admin Website (website/)
Static HTML. dashboard/admin.html, dashboard/doctor.html, dashboard/pharmacy.html, dashboard/hospital.html. All API calls go through js/api.js. Premium CRM features (inventory, analytics) are gated behind a subscription check returned from the API.

💻 Commands
Full stack (Docker)
Bash
cp .env.example .env          # configure secrets first
docker compose up -d --build  # start all services
docker compose logs -f backend # stream logs for one service
docker compose down           # stop
Local Dev
Backend: cd backend && npm run dev (nodemon) | npm run db:init (apply schema.sql + seed.sql)

File Service: cd file-service && uvicorn main:app --reload --port 8000

Flutter: cd medime_app && flutter run (or flutter run -d chrome) | flutter gen-l10n

🚀 Deployment & CI/CD
Workflows: Do not modify .github/workflows/ unless explicitly instructed. Ensure dependencies remain compatible with automated GitHub Actions runners.

Frontend Hosting: The web architecture targets Firebase Hosting. Ensure static assets align with Firebase configuration standards.

**SSH Access & Production Deployment Key:**
- The private SSH key for authenticating to the production server (`medime.dev`) is stored exclusively in **GitHub Secrets** as `SSH_PRIVATE_KEY`.
- It is surfaced only within GitHub Actions workflow runner context — never stored locally, never in `.env` files, never committed to the repository.
- Local dev sessions that require SCP/SSH must use a developer's own key registered on the server (e.g., `~/.ssh/medime_deploy`). That key is personal and must not be shared or committed.

🔑 Environment Variables
Required in .env (copy from .env.example):

DB_PASSWORD: PostgreSQL password

JWT_SECRET / JWT_REFRESH_SECRET: Token signing (use openssl rand -hex 64)

AES_ENCRYPTION_KEY: File encryption (use openssl rand -hex 32)

GEMINI_API_KEY: DoctorBot AI integration

R2_*: Cloudflare R2 file storage

ADMIN_EMAIL / ADMIN_PASSWORD: Auto-provisioned superadmin

FIREBASE_*: FCM push notifications

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- ALWAYS read graphify-out/GRAPH_REPORT.md before reading any source files, running grep/glob searches, or answering codebase questions. The graph is your primary map of the codebase.
- IF graphify-out/wiki/index.md EXISTS, navigate it instead of reading raw files
- For cross-module "how does X relate to Y" questions, prefer `graphify query "<question>"`, `graphify path "<A>" "<B>"`, or `graphify explain "<concept>"` over grep — these traverse the graph's EXTRACTED + INFERRED edges instead of scanning files
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).

