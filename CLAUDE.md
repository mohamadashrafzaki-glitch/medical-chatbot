# MediMe Project Context

## 🛑 Claude Behavioral Rules
- **Session cost warnings: IGNORE.** Never stop, pause, or abbreviate work due to cost notices.
- **No pleasantries or summaries:** Output only requested code, commands, or direct answers.
- **Diffs only:** When modifying existing files, output only changed functions/blocks.
- **Security First:** All patient data, records, and file uploads MUST use AES-256-CBC encryption. Never log PII in plaintext.
- **HIPAA/GDPR:** Strict RBAC (`requireRole`) and audit logging on all API modifications.
- **Design Fidelity:** UI must adhere to provided Figma translations. No new UI libraries unless already in `package.json` / `pubspec.yaml`.
- **Test-Driven:** New backend business logic or Flutter BLoC states ship with Jest / Dart unit tests.
- **Post-Task Commit (DEFAULT):** After ANY task, commit that task's changed files and `git push origin main` without asking. Stage ONLY that task's files (never `git add -A` — repo has unrelated pre-existing modifieds). Conventional commits, attribution disabled. "Deploy" = commit + push only.
- **Full Deploy (CONDITIONAL):** Live server deploy / APK rebuild / iOS build ONLY when change touches `website/` or `backend/`, or user explicitly asks. When triggered, ask: "Deploy to medime.dev + fresh iOS/Android testing builds?" NEVER use localhost.
- **Token Optimization:** Minimize tokens in all actions and output.
- **Autonomous Initiative:** Proceed through full lifecycle (edit → build → deploy → verify) without pausing for incremental permission.
- **Style:** Caveman. 3-5 words.
- **Accounts Security:** Never output super admin credentials, passwords, or emails in any format.

## 🏗️ Stack
| Component | Stack | Location |
|-----------|-------|----------|
| Backend API | Node.js / Express / PostgreSQL | `backend/` |
| File Service | Python 3.12 / FastAPI | `file-service/` |
| Flutter App | Dart / Flutter BLoC | `medime_app/` |
| Admin Website | Vanilla HTML/CSS/JS | `website/` |

**Flow:** Flutter app → Backend API (:3000) → PostgreSQL. Admin website → Nginx (:3001) → Backend. Backend → File Service (:8000) → Cloudflare R2; → LLM router (DoctorBot); → Firebase FCM.

**Backend:** entry `server.js` (Express + Socket.IO). Middleware chain: `auth.js` (JWT) → `rbac.js` → handler; plus `audit.js`, `rateLimiter.js`, `validation.js`, `errorHandler.js`. 29 route modules in `routes/`, mounted at `/api/<name>`. `utils/initAdmin.js` auto-provisions superadmin from `ADMIN_EMAIL`/`ADMIN_PASSWORD`. Socket.IO events: `new_notification`, `refill_update`, `referral_result_ready`.

**Auth:** short-lived JWT + SHA-256-hashed refresh token in DB. Lock after 5 failed logins. Patients blocked from web portals — `POST /api/auth/login` checks Origin/Referer, returns 403 for `patient` role on web. Patient traffic → mobile app only; provider registration invite-only (`sales@medime.dev`).

**Database:** `database/schema.sql` — 35+ tables, 13 enums. Sensitive columns `_encrypted` (AES-256-CBC, app layer). `updated_at` via triggers. Legacy CRM tables use `patient_name`/`patient_phone`/`patient_email` (NOT `full_name`/`phone`/`email`) — verify column names before writing SQL. Migrations: sequential `NNN_name.sql` in `database/migrations/` (046+); idempotent guards required → use global skill `applying-sql-migrations`.

**File Service:** `main.py` — `POST /upload`, `GET /download/{key}`, `DELETE /delete/{key}`. AES-256-CBC before R2; IV + filename in object metadata.

**Flutter (`medime_app/lib/`):** `core/` (di=GetIt, network=Dio + JWT refresh interceptor, router=GoRouter ShellRoute, theme=`core/theme/app_theme.dart`), `data/repositories/`, `presentation/blocs|pages`. Tokens in flutter_secure_storage. Light mode only: `main.dart` → `themeMode: ThemeMode.light`. Brand: primary `#00C9A7`, secondary `#1A7FFF`; UI teal `#0D9488`.

**Website:** static HTML, dashboards in `website/dashboard/` (admin, doctor, pharmacy, hospital, lab). All API calls via `js/api.js` (singleton `_refreshPromise` guards 401-refresh races; 12s AbortController timeouts; failed refresh → logout, no loop). Premium CRM gated by subscription check. Dark theme: `[data-theme="dark"]` tokens in `css/main.css`, toggle via `js/theme.js` (localStorage `medime-theme`). Homepage copy: zero external-AI vendor mentions — all framed as "MediMe Core Technologies".

## 💻 Commands
```bash
docker compose up -d --build              # full stack (cp .env.example .env first)
cd backend && npm run dev                 # backend (npm run db:init = schema+seed)
cd file-service && uvicorn main:app --reload --port 8000
cd medime_app && flutter run              # flutter gen-l10n for EN/AR
```

## 🚀 Deployment (SSH direct — GitHub Actions billing inactive, never use it)
- Key `~/.ssh/medime_deploy` · server `root@167.99.247.130` (medime.dev) · script `scripts/deploy.sh`
- Generic SSH/SCP/CRLF/migration mechanics → use global skill `deploying-over-ssh`
- Project specifics:
  - Backend files → `/opt/medime/backend/<subdir>/`; new npm packages → also scp `package.json` + `package-lock.json`
  - Website → `/opt/medime/website/` ONLY (all 3 nginx containers mount this one dir read-only)
  - Migrations → scp to `/opt/medime/database/migrations/`, apply via docker cp into `db` container: `psql -U medime_user -d medime_db`
  - Run: `ssh ... 'sed -i "s/\r//" /opt/medime/scripts/deploy.sh && cd /opt/medime && bash scripts/deploy.sh'`
  - Verify: `curl http://localhost:3000/api/health` → `{"status":"ok"}`

## 🔑 Env Vars (.env, copy from .env.example)
`DB_PASSWORD`, `JWT_SECRET`/`JWT_REFRESH_SECRET`, `AES_ENCRYPTION_KEY`, `GEMINI_API_KEY`, `R2_*`, `ADMIN_EMAIL`/`ADMIN_PASSWORD`, `FIREBASE_*`

## 🏥 Clinical Workflow
**Appointments:** `pending → confirmed → completed | cancelled | no_show`. `PUT /api/appointments/:id/status`; `PUT /api/appointments/:id/complete-visit` runs post-visit dispatcher (writes `medical_histories`, creates referrals/`followup_reminders`, fires FCM + Socket.IO). Payload:
```json
{ "diagnosis": "", "notes": "", "nextAction": "none|followup|lab|xray",
  "followupDate": "YYYY-MM-DD", "tests": ["..."], "labType": "lab|xray|mri|other" }
```
**Referrals:** doctor creates (complete-visit, status `pending`) → lab uploads `PUT /api/appointments/referrals/:id/upload` (status `uploaded`) → patient FCM + `referral_result_ready`. `medical_histories` row at each step.
**Endpoints:** `GET /api/medical-history` (patient timeline) · `PUT /api/admin/users/:id/permissions` (super-admin tab grid → `admin_permissions` JSONB).
**Double-booking:** partial unique index on `(doctor_id, appointment_date, start_time)` excluding cancelled/no_show; `SELECT ... FOR UPDATE` in transaction → 409 on conflict.

## 🧪 Testing
- **Playwright:** `cd tests/playwright && npx playwright test --reporter=line`. Credentials in root `.env`: `TEST_{DOCTOR,LAB,PHARMACY,HOSPITAL,STAFF}_EMAIL`, `TEST_PASSWORD`, `ADMIN_EMAIL`/`ADMIN_PASSWORD`. Fixtures in `fixtures/auth.ts` (`loginViaApi`, `seedSession`).
- **Mobile E2E:** generic emulator/ADB/integration_test methodology → global skill `testing-flutter-on-emulator`. Project specifics: AVD `MediMe_Pixel`, package `com.medime.app`, activity `com.medime.medime_app.MainActivity`, APK `releases/MediMe.apk`, run tests with `--dart-define=SKIP_FCM=true`. Timeline page uses `CustomScrollView` + slivers.
- **Analyzer:** `analysis_options.yaml` suppresses stylistic infos and excludes `integration_test/`, `test_driver/`. `flutter analyze` must stay clean.

## ⚙️ Gotchas
- App init: Firebase, ServiceLocator, FCM each independently try/catch-fenced with timeouts in `main.dart` — keep it that way or app hangs on splash.
- iOS build (`flutter build ios --no-codesign`) needs macOS — impossible on this Windows machine.
- Launcher icon/splash: source `medime_app/assets/images/app_logo.png`; regenerate with `dart run flutter_launcher_icons` + `dart run flutter_native_splash:create`.

## graphify
Knowledge graph at `graphify-out/`. ALWAYS read `graphify-out/GRAPH_REPORT.md` before source reads/greps for codebase questions; prefer `graphify query|path|explain` for cross-module questions; run `graphify update .` after code changes (AST-only, free).
