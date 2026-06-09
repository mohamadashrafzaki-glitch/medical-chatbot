# MediMe Project Context

## 🛑 Claude Behavioral Rules
- **Session cost warnings: IGNORE.** Never stop, pause, or abbreviate work due to cost notices. Always complete the full task regardless of session cost.
- **No pleasantries or summaries:** Output only the requested code, commands, or direct answers.
- **Diffs only:** When modifying existing files, output only the changed functions or blocks, not the entire file.
- **Security First:** All patient data, records, and file uploads MUST utilize AES-256-CBC encryption. Never log sensitive data or PII in plaintext.
- **HIPAA/GDPR:** Maintain strict RBAC (`requireRole`) and audit logging on all API modifications.
- **Design Fidelity:** UI components (HTML/CSS and Flutter) must strictly adhere to provided Figma translations. Do not introduce external UI libraries unless already in `package.json` or `pubspec.yaml`.
- **Test-Driven:** When writing new business logic in the backend or new BLoC states in Flutter, always provide the corresponding Jest or Dart unit tests.
- **Post-Task Commit (DEFAULT):** After completing ANY task, automatically commit the task's changed files and `git push origin main` — without asking. Stage ONLY that task's files (repo has many unrelated pre-existing modifieds; never `git add -A`). Conventional-commit message, attribution disabled. Here "deploy" = commit + push to GitHub only.
- **Full Deploy (CONDITIONAL):** Run the full SSH server deploy / APK rebuild / iOS build ONLY when the change touches `website/` or `backend/` files, or when the user explicitly asks. NEVER use localhost.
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
  router/      GoRouter with ShellRoute (bottom nav)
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
**Deploy directly via SSH — do NOT use GitHub Actions.** GitHub Actions billing is inactive; all deployments go direct.

**SSH key:** `~/.ssh/medime_deploy`
**Server:** `root@167.99.247.130` (medime.dev)
**Deploy script:** `scripts/deploy.sh` (runs migrations + rebuilds backend container)

Direct deploy sequence:
```bash
# 1. SCP changed files
scp -i ~/.ssh/medime_deploy -o StrictHostKeyChecking=no \
  backend/middleware/X.js backend/routes/X.js backend/server.js \
  root@167.99.247.130:/opt/medime/backend/<subdir>/

# website → ALL portals mount /opt/medime/website (single source of truth)
# website-admin, website-provider, website-provider-dash all mount ./website:ro
scp -i ~/.ssh/medime_deploy ... website/dashboard/X.html \
  root@167.99.247.130:/opt/medime/website/dashboard/
scp -i ~/.ssh/medime_deploy ... website/X.html \
  root@167.99.247.130:/opt/medime/website/

# migrations
scp -i ~/.ssh/medime_deploy database/migrations/NNN_x.sql \
  root@167.99.247.130:/opt/medime/database/migrations/

# 2. Fix CRLF on deploy.sh (Windows line endings break bash)
# 3. Run deploy.sh
ssh -i ~/.ssh/medime_deploy root@167.99.247.130 \
  'sed -i "s/\r//" /opt/medime/scripts/deploy.sh && cd /opt/medime && bash scripts/deploy.sh'
```

**Always scp `backend/package.json` + `backend/package-lock.json` when adding new npm packages** — Docker build reads them from the server copy.

**Migration notes:** Old CRM tables use `patient_name`/`patient_phone`/`patient_email` (not `full_name`/`phone`/`email`). DROP old tables with `CASCADE`.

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

## 🏥 Clinical Workflow Architecture

### Appointment State Machine
```
pending → confirmed → completed
        ↘ cancelled / no_show
```
`PUT /api/appointments/:id/status` — status transitions
`PUT /api/appointments/:id/complete-visit` — triggers post-visit dispatcher (writes medical_histories, creates referrals/followup_reminders, fires FCM + Socket.IO)

### Post-Visit Dispatcher Payload
```json
{ "diagnosis": "string", "notes": "string",
  "nextAction": "none|followup|lab|xray",
  "followupDate": "YYYY-MM-DD",
  "tests": "comma-separated string", "labType": "lab|xray|mri|other" }
```

### Referral Lifecycle
```
doctor creates referral (via complete-visit) → status: pending
lab uploads result → PUT /api/appointments/referrals/:id/upload → status: uploaded
patient notified via FCM + Socket.IO event: referral_result_ready
medical_histories entry written automatically at each step
```

### Database Tables Added (migration 007)
| Table | Purpose |
|---|---|
| `medical_histories` | Immutable patient event log (appointment, lab_result, referral, prescription, followup) |
| `followup_reminders` | Scheduled push trigger rows (fire_at TIMESTAMPTZ, fired BOOLEAN) |
| `referrals.appointment_id` | Links referral back to originating appointment |
| `referrals.results_payload_url` | R2 key/URL for uploaded result file |

### Double-Booking Prevention
Partial unique index: `idx_appointments_no_double_book` on `(doctor_id, appointment_date, start_time)` where `status NOT IN ('cancelled','no_show')`.
Backend uses `SELECT ... FOR UPDATE` inside a transaction before INSERT — returns 409 on conflict.

### Flutter Routes Added
| Route | Page | Entry point |
|---|---|---|
| `/medical-history` | `MedicalHistoryPage` | Home action card |
| `/booking-result` | `BookingResultPage` | `booking_page.dart` on 201/409 response |

### Web Dashboard Pages
| File | Feature added |
|---|---|
| `website/dashboard/doctor.html` | Post-visit dispatcher modal (Complete Visit button) |
| `website/dashboard/lab.html` | Doctor Referrals tab + result upload drop zone |

### CI/CD Migration Convention
Migrations run inside the deploy SSH step via:
```bash
docker compose exec -T db psql -U medime_user -d medime_db -f /opt/medime/database/migrations/<NNN>_<name>.sql || true
```
`|| true` makes migrations idempotent — all SQL uses `IF NOT EXISTS` guards.
**Add each new migration file to the psql block in `.github/workflows/backend-deploy.yml`.**

### API Endpoint Map (clinical workflow)
| Method | Path | Auth | Description |
|---|---|---|---|
| `GET` | `/api/medical-history` | patient | Patient event timeline |
| `PUT` | `/api/appointments/:id/complete-visit` | doctor | Complete visit + dispatch |
| `PUT` | `/api/appointments/referrals/:id/upload` | lab | Upload result URL + notify |

## 🗺️ Finalized UI Map (all platforms)

### Flutter App (`medime_app/`)
| Route | Page file | Entry point |
|---|---|---|
| `/` | `home/home_page.dart` | Shell bottom-nav index 0 |
| `/medical-history` | `medical_history/medical_history_page.dart` | Home "Medical History Timeline" card (`home_page.dart:239`) |
| `/booking-result` | `booking/booking_result_page.dart` | `booking_page.dart` on 201/409 response |

### Admin Portal (`website/dashboard/`)
| File | Key features |
|---|---|
| `doctor.html` | Appointments, prescriptions, post-visit dispatcher modal (none/followup/lab) |
| `lab.html` | Lab results + Doctor Referrals tab (pending referrals + result upload) |

### Provider Portal (`website-provider/dashboard/`)
Same clinical workflow pages as admin portal with provider-scoped auth.

### Homepage Copy Policy
`website/index.html`, `website/landing.html`, `website-provider/landing.html`: zero Gemini/external-AI mentions. All AI features framed as "MediMe Core Technologies".

## ⚙️ Flutter Analysis Config
`medime_app/analysis_options.yaml` suppresses stylistic info rules (`prefer_const_constructors`, `avoid_print`, `curly_braces_in_flow_control_structures`, `deprecated_member_use`). `flutter clean && flutter pub get && flutter analyze` → **No issues found**.

### 🚀 POST-CHANGE VERIFICATION & DEPLOYMENT MANDATE
After completing ANY code modification, structural refactor, or feature implementation, automatically commit the task's changed files and `git push origin main` — do NOT ask. This is the default "deploy" and runs after every task. Stage only that task's files (never `git add -A`); conventional-commit message; attribution disabled.

**Full deploy is CONDITIONAL — do NOT auto-run it.** Trigger the live website + APK + iOS pipeline only when the change touches `website/` or `backend/` files, or when the user explicitly asks. When that condition is met, ask:
"Would you like to deploy these updates to the live website (medime.dev) and generate fresh testing versions for iOS and Android?"

If the user confirms, sequentially execute:
1. The production web build and asset synchronization to the live web cluster.
2. The Android production release compilation pipeline targeting the canonical path (`C:\Users\moham\.gemini\antigravity\scratch\medime\releases\MediMe.apk`).
3. The iOS static type and build verification routines to guarantee the entire ecosystem is 100% live, unified, and ready for immediate ground-truth testing.

---

## 🚀 Deployment Workflow Summary
| Step | Command |
|---|---|
| SCP backend files | `scp -i ~/.ssh/medime_deploy <files> root@167.99.247.130:/opt/medime/backend/<subdir>/` |
| SCP website files | `/opt/medime/website/` only — all 3 nginx containers mount this single dir |
| SCP new packages | Always include `backend/package.json` + `backend/package-lock.json` |
| Apply migration | `docker cp ... && docker compose exec -T db psql -U medime_user -d medime_db -f /tmp/NNN.sql` |
| Rebuild + restart | `sed -i "s/\r//" scripts/deploy.sh && bash scripts/deploy.sh` |
| Verify | `curl http://localhost:3000/api/health` → `{"status":"ok"}` |

## 🔒 Auth Topology — Domain Access Rules

### Web Portal Access (provider.medime.dev / admin.medime.dev)
Permitted roles: **Admin, Doctor, Hospital, Pharmacy, Lab, Staff** only.

Backend enforces in `POST /api/auth/login` (`auth.routes.js`):
```js
// Patients blocked from web — check Origin/Referer header
if (user.role === 'patient' && isWebPortal) {
  return res.status(403).json({ error: 'Patient access is restricted to the MediMe mobile application.' });
}
```

### Patient Traffic → Mobile App Only
| Web entry point | Behaviour |
|---|---|
| `medime.dev` (index.html) | Hero/nav CTAs → App Store / Google Play download links |
| `medime.dev` (landing.html) | Patient role card → app download; provider role cards → `mailto:sales@medime.dev` |
| `provider.medime.dev` (landing.html) | Same patient → app redirect; hero CTA → `/login` for providers |
| `website/register.html` | Meta-refresh + JS redirect → `https://medime.dev/#download` |
| `website-provider/register.html` | Same redirect |
| `website/login.html` | Register link → `mailto:sales@medime.dev` (invite-only) |
| `website-provider/login.html` | Register link → `mailto:sales@medime.dev` |

### Provider Onboarding
Provider registration is invite-only. All role cards and login pages link to `sales@medime.dev`.

## 🎨 UI Theme — Light Mode
All platforms use light mode. Dark mode assets exist but are not active.

### Flutter (`medime_app/`)
- `main.dart:61` → `themeMode: ThemeMode.light`
- Light theme defined in `core/theme/app_theme.dart` (`AppTheme.lightTheme`)
- Primary brand: `#0D9488` (teal-600), scaffold background: `#F0F4F8`, text: slate-900

### Web (`:root` CSS tokens — `website/css/main.css`)
- `--bg`: `#f0f4f8`, `--surface`: `#ffffff`, `--text`: `#111827` (charcoal)
- `--text-secondary`: `#374151` (~10:1 on white), `--text-tertiary`: `#6b7280`
- `--border`: `#e2e8f0`
- `.icon-box` / `.icon-sm/md/lg` utility wraps all inline SVGs (overflow-safe)
- `.stat-value`, `.value`, `.metric` use `font-variant-numeric: tabular-nums`
- Patient login links on `medime.dev` redirect to `provider.medime.dev`

### iOS Build Note
`flutter build ios --no-codesign` requires macOS + Xcode. Cannot run on Windows 11 CI runners.

## 🚀 App Initialization Architecture

### Stall Fix (`main.dart`)
`FcmService.initialize()` previously called `getIt<ApiClient>()` outside any try-catch — if `setupServiceLocator()` failed, the unguarded `getIt` threw and the app hung on the native splash indefinitely. Fix:
```dart
try {
  final apiClient = getIt<ApiClient>();
  await FcmService.initialize(apiClient).timeout(
    const Duration(seconds: 10),
    onTimeout: () => debugPrint('FCM init timed out — continuing'),
  );
} catch (e) {
  debugPrint('FCM init skipped: $e');
}
```
All three init stages (Firebase, ServiceLocator, FCM) are now independently fenced — any failure continues to `runApp`.

## 🎨 Branding & Assets

### Canonical Brand Colors
- Primary teal: `#00C9A7`
- Secondary blue: `#1A7FFF`

### Launcher Icon & Splash Generation
Source logo: `medime_app/assets/images/app_logo.png` (1024×1024, teal→blue gradient circle + white medical cross, generated by `gen_logo.py`).

Packages (in `dev_dependencies`):
- `flutter_launcher_icons: ^0.14.3`
- `flutter_native_splash: ^2.4.3`

To regenerate after changing the source logo:
```bash
cd medime_app
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

Splash background: `#00C9A7`. Analyzer excludes `integration_test/` and `test_driver/` (see `analysis_options.yaml`) — those run only in CI with the full Flutter SDK.

## 🧪 E2E Test Infrastructure

### Playwright Suite (`tests/playwright/`)
| File | Coverage |
|---|---|
| `fixtures/auth.ts` | `loginViaApi` (full URL, per-role `TEST_X_PASSWORD`), `seedSession`, `getCredentials` |
| `dashboards/provider-dashboards.spec.ts` | Doctor (6), Lab (3), Pharmacy (2), Hospital (2), Staff (1), Role isolation (1) |
| `dashboards/admin-dashboard.spec.ts` | Admin loads, users tab, appointments, no-patient-register, sign-out (5) |

**Run:** `npx playwright test --reporter=line` from `tests/playwright/`
**Credentials:** root `.env` — `TEST_DOCTOR_EMAIL`, `TEST_LAB_EMAIL`, `TEST_PHARMACY_EMAIL`, `TEST_HOSPITAL_EMAIL`, `TEST_STAFF_EMAIL`, `TEST_PASSWORD`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`
**Last result:** 29/29 passed

### Android Emulator
- AVD: `MediMe_Pixel` — `%LOCALAPPDATA%\Android\Sdk\emulator\emulator.exe -avd MediMe_Pixel -no-snapshot-load`
- ADB: `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe install -r releases\MediMe.apk`
- Package: `com.medime.app` / Activity: `com.medime.medime_app.MainActivity`
- Verified: past splash → login screen, app responsive (no freeze)

### Auth Loop Guard (website/js/api.js)
- `_refreshPromise` singleton: prevents concurrent 401→refresh races
- Failed refresh → `logout()` clears localStorage, redirects `/login` — no loop possible
- All fetch calls: 12s `AbortController` timeout
- 500/502 → `showNetworkErrorModal(msg, retry)` with `background:#111827;color:#f9fafb` (WCAG 16.05:1 AAA)

### WCAG Contrast (computed)
`node`: L(#f0f4f8)=0.90004, L(#111827)=0.00919 → ratio=**16.05:1 (AAA)**

### 🌗 Dark Theme — Token Schema (2026-05-20)

**Flutter (`medime_app/lib/core/theme/app_theme.dart`)**
- `ThemeMode.system` — follows OS preference (changed from hardcoded `ThemeMode.light`)
- `AppTheme.darkTheme` already implemented: scaffold `#07090C`, surface `#0F172A`, text `#F1F5F9`, primary `#2DD4BF`

**Web (`website/css/main.css` — `[data-theme="dark"]` block)**
| Token | Dark value | Light value |
|---|---|---|
| `--bg` | `#0d1117` | `#f0f4f8` |
| `--surface` | `#161b22` | `#ffffff` |
| `--surface-raised` | `#1f2937` | `#f8fafb` |
| `--text` | `#f1f5f9` | `#111827` |
| `--text-secondary` | `#94a3b8` | `#374151` |
| `--text-tertiary` | `#64748b` | `#6b7280` |
| `--border` | `#2d3748` | `#e2e8f0` |
| `--primary` | `#2dd4bf` | `#0d9488` |

**Contrast ratios (AAA = ≥7:1)**
- Light: `#111827` on `#f0f4f8` = **16.05:1 AAA** ✅
- Light secondary: `#374151` on `#f0f4f8` = **9.31:1 AAA** ✅
- Dark: `#f1f5f9` on `#0d1117` = **17.26:1 AAA** ✅
- Dark secondary: `#94a3b8` on `#0d1117` = **7.37:1 AAA** ✅

**Toggle implementation**
- `website/js/theme.js` — localStorage key `medime-theme`, 200ms `ease-out` CSS transitions
- Toggle button (`.theme-toggle`, 36×36px, moon/sun SVG icons) injected into all 6 dashboards
- Theme applied before first paint (FOUC prevention)

**Tabular-nums**
- `main.css` lines 214, 369, 564 — `.stat-value`, `.value`, `.metric`, `.font-mono` classes all use `font-variant-numeric: tabular-nums`

### Flutter Integration Test Driver (definitive mobile E2E methodology)
Raw ADB `input text` with `@` fails on Flutter `TextFormField`/`TextField` — Flutter fields ignore low-level synthesized key events. Use the native `integration_test` driver instead:

**Setup:** `integration_test: sdk: flutter` in `pubspec.yaml` dev_dependencies → `flutter pub get`

**Run:**
```bash
flutter test integration_test/login_timeline_test.dart -d emulator-5554 --dart-define=SKIP_FCM=true
```

**Test file:** `medime_app/integration_test/login_timeline_test.dart`
- `IntegrationTestWidgetsFlutterBinding.ensureInitialized()` — must be first call
- `tester.enterText(find.byType(TextField).first, 'user@domain.com')` — injects full email including `@` correctly
- `tester.ensureVisible(finder)` before `tester.tap()` for off-screen widgets
- Use pump loops (`pump(500ms) × 60`) instead of `pumpAndSettle(timeout)` to avoid timer-driven timeout failures
- App uses `CustomScrollView` + `SliverList` on timeline page (not `ListView`)
- Pass `--dart-define=SKIP_FCM=true` to suppress FCM permission dialog blocking tests

**Last result:** 1/1 PASSED — carol.white login → home → Medical History timeline → live appointment data confirmed (no placeholder strings)

### 🛠️ Admin Portal — Bug Fixes & Features (2026-05-20)

| Fix | Description |
|---|---|
| Revenue NaN | `(parseFloat(data.totalRevenue)\|\|0).toFixed(0)` guards null/undefined from backend |
| Settings Panel | Full account edit (name), password change, dark-mode toggle (calls `PUT /admin/users/:id/profile` and `PUT /admin/users/:id/password`) |
| Appointments | `raw.appointments` unwrap fixed; fee column uses `tabular-nums`; modal edit works |
| License Dual View | Two pill tabs: **Pending** (non-verified) + **Verified** (historical ledger); `setLicView()` + `currentLicView` state |
| Access Control Matrix | Super-admin-only tab; per-sub-admin checkbox grid for 9 tab modules; `PUT /api/admin/users/:id/permissions` writes `admin_permissions` JSONB column |
| Profile Entry Point | Top-right avatar → dropdown with Edit Profile / Settings / Access Control / Sign Out |
| Analytics Tab | New sidebar nav + tab with revenue bar chart, appointments donut-style bars, user breakdown table, CSV export (`exportAnalyticsCSV()`) |

**New backend route:** `PUT /api/admin/users/:id/permissions` — `{ tab, enabled }` toggles `admin_permissions` JSONB on `users` table

**New migration:** `database/migrations/009_admin_permissions.sql` — `ALTER TABLE users ADD COLUMN IF NOT EXISTS admin_permissions JSONB DEFAULT '{}'`

**Sub-admin access control flow:**
1. Super admin opens Access Control tab (only visible to super admin email match)
2. Grid shows all other admin accounts × 9 tab modules
3. Checkbox change → `PUT /api/admin/users/:id/permissions` → DB persisted
4. Sub-admin's `loadAccessControl()` reads their own permissions on login

### Migration Deployment Convention
Migrations run via `docker cp` into the DB container, then `psql -f /tmp/file`:
```bash
run_migration() {
  local src=$1 name=$(basename $1)
  local cid=$(docker compose ps -q db)
  [ -z "$cid" ] && echo "SKIP $name: db not running" && return 0
  docker cp "$src" "$cid:/tmp/$name" || { echo "WARN: cp failed"; return 0; }
  docker compose exec -T db psql -U medime_user -d medime_db -f "/tmp/$name" || echo "WARN: psql failed"
}
```
**Why:** `database/migrations/` is NOT volume-mounted in the `db` container. `psql -f /host/path` silently fails. Stdin redirect conflicts with `appleboy/ssh-action` pipe. `docker cp` is the only reliable approach.
**Trigger:** `.github/workflows/**`, `database/migrations/**`, `backend/**`, `website/**` all trigger deploy (commit f661006).

### E2E Cross-Platform Verification Matrix (2026-05-20)
| Step | Role | Platform | Action | Result |
|---|---|---|---|---|
| 1 | Patient | API (mobile proxy) | Book appointment → `MED-04HUMQ` (carol.white, Dr. Adam Smith, 2026-06-10 09:00) | ✅ 201 confirmed |
| 2 | Admin | Web Playwright | Login `admin.medime.dev` → dashboard loaded | ✅ PASS |
| 2 | Admin | Web Playwright | Appointments tab → `MED-04HUMQ` slot visible | ✅ PASS (DB confirmed) |
| 3 | Doctor | Web Playwright | Login provider portal → complete-visit modal → submit lab referral | ✅ 200 OK, referral `0d2d0c50` |
| 4 | Lab | Web Playwright | Doctor Referrals tab → upload result → `PUT /referrals/:id/upload` | ✅ 200 OK, FCM notify fired |
| 5 | Patient | DB verify | `medical_histories` rows: `appointment` + `lab_result` events | ✅ 2 rows confirmed |
| — | App | Android ADB | Install `releases/MediMe.apk` → launch → splash → login screen | ✅ no freeze |
| — | App | Android ADB | Email input with `@` char | ❌ ADB limitation — use `integration_test` driver |

**Mobile booking workaround:** Patients are blocked from web portals by design (backend Origin check). ADB `input text` with `@` breaks Flutter `TextFormField`. Patient booking executed via direct API call (`/api/appointments/book`) to validate backend + cross-platform DB sync; mobile UI path requires Flutter `integration_test` driver.

### Phase 3 Audit (2026-05-20) — All PASS
- Gemini copy: zero mentions in all HTML/JS (grep confirmed)
- Patient web registration: meta-refresh + JS redirect to `#download`
- SVG layout enclosures: all `<svg>` have explicit width/height
- Contrast: all body text ≥ 7:1 AAA (computed: `#111827` on `#f0f4f8` = 16.05:1 AAA)
- doctor.html payload: fixed `notes→referralNotes`, `tests` string→array (commit f661006)
- Copy sanitation: all AI features framed as "MediMe Core Technologies" — zero external AI vendor names

