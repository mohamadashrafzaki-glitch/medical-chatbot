# MediMe Product Map
> Generated: 2026-05-17 | Scope: full monorepo — Flutter app, Node backend, 6 web dashboards, CI/CD

---

## Current Feature Inventory

### Patient App (Flutter — `medime_app/lib/`)

| Surface | Status | Notes |
|---|---|---|
| Auth flow | ✅ | Login → JWT → MFA-verify → email-verify → home. Dio refresh interceptor, tokens in `flutter_secure_storage`. |
| GoRouter shell | ✅ | 17 shell routes + 6 auth routes. `_RefreshStream` bridges AuthBloc → redirect. |
| Home dashboard | ✅ | Profile header, next-appointment card, 10-item action grid, notification badge, shimmer skeletons. |
| Booking | ✅ | Doctor browse → detail → slot picker → `POST /appointments/book` (409-aware). Result page: success / conflict / error. |
| Medical history timeline | ✅ new | Event-type color spine, pull-to-refresh, document link tap, empty state. |
| Schedule | ✅ | Appointment list, pull-to-refresh. |
| Medications | ✅ | Stock tracking, low-stock alert on home card. |
| Lab results | ✅ | `/lab-results` page. |
| Pharmacy order | ✅ | `/pharmacy-order` page. |
| Family care | ✅ | Dependent management. |
| Reports | ✅ | List + detail routes. |
| DoctorBot chatbot | ✅ | On-prem LangGraph triage engine (Ollama). Structured symptom triage → ≤3 diagnoses + specialty + Book button. |
| Notifications | ✅ | FCM inbox. |
| Profile + Security | ✅ | `/profile` + `/security-settings`. |
| Localization | ⚠️ | EN/AR ARB files exist; ~60% of strings use `l.t()` — remainder hardcoded English. |
| Offline mode | ❌ | No Dio cache interceptor, no retry queue, no offline banner. |
| Error boundaries | ❌ | All `catch` blocks silently set `_loading = false` — blank screen on API failure. |
| Crash reporting | ❌ | No Sentry / Crashlytics. |
| FCM deep links | ⚠️ | Push received but tap does not route to specific screen. |

---

### Provider Hub (Web — `website/dashboard/`)

| Dashboard | Tabs | Status |
|---|---|---|
| **admin.html** | Overview, Users, Hospitals, Labs, Pharmacies, Staff, Analytics, Settings | ✅ Full CRUD |
| **doctor.html** | Overview, Appointments, Patients, Prescriptions, Referrals, CRM, Profile | ✅ + post-visit modal (new) |
| **hospital.html** | Overview, Departments, Staff, Beds, Analytics, Profile | ⚠️ Bed management unverified |
| **pharmacy.html** | Overview, Inventory, Orders, Refills, Profile | ✅ |
| **lab.html** | Orders, Results, Doctor Referrals, Catalog, Profile | ✅ + referral upload (new) |
| **staff.html** | Overview, Schedule, Profile | ⚠️ Minimal — schedule only |

**Shared web layer:**
- `website/js/api.js` — JWT ApiClient, 60s GET cache, singleton refresh race guard, toast + formatDate
- `website/login.html` — domain-aware auth (`IS_ADMIN_PORTAL`), clean URL routing per role
- `website/css/main.css` — design system tokens, shimmer, badge, modal styles

---

### Backend API (`backend/`)

| Module | Prefix | Key capabilities |
|---|---|---|
| Auth | `/api/auth` | register, login (MFA), refresh, logout, verify-email, forgot/reset-password |
| Users | `/api/users` | profile CRUD |
| Doctors | `/api/doctors` | directory, availability, `me` endpoint |
| Appointments | `/api/appointments` | book (SELECT FOR UPDATE, 409 on conflict), status, cancel, complete-visit, referral-upload |
| Medical History | `/api/medical-history` | patient event timeline (new) |
| Medications | `/api/medications` | CRUD, refill requests |
| Reports | `/api/reports` | prescriptions, clinical notes |
| Chat | `/api/chat` | DoctorBot — routes to on-prem LangGraph triage engine (Ollama). AI extracts symptoms→keys; deterministic algorithm returns ≤3 diagnoses + specialty + booking signal |
| Notifications | `/api/notifications` | FCM inbox, mark-read |
| Lab | `/api/lab` | orders, directory, doctor-referrals |
| Admin | `/api/admin` | platform CRUD (role: admin) |
| Pharmacy | `/api/pharmacy` | inventory, orders |
| Hospital | `/api/hospital` | departments, beds |
| Schedule | `/api/schedule` | availability slots |
| GDPR | `/api/gdpr` | data export, erasure |
| Staff | `/api/staff` | staff CRUD |
| Refills | `/api/refills` | pharmacy refill queue |
| Family | `/api/family` | dependent management |

**Security posture:**
- Rate limits: global 1000 req/15min, auth 100/15min, chat 60/min
- JWT: short-lived access + refresh (SHA-256 hashed in DB), account lock after 5 failures
- AES-256-CBC on all sensitive columns and file uploads
- Audit logging on all mutation routes
- Helmet CSP, HPP, CORS with origin allowlist

---

## Stage 2 — Bug Register

### CRITICAL (production-breaking)

| ID | Bug | File:line | Fix |
|---|---|---|---|
| C1 | `provider.medime.dev` absent from CORS allowlist — all provider dashboard API calls blocked | `server.js:54` | ✅ Fixed |
| C2 | Socket.IO origin list also missing `provider.medime.dev` — real-time events dead on provider portal | `server.js:27` | ✅ Fixed |
| C3 | `medical-history.routes.js` imported `authenticateToken` (undefined) — every GET throws 500 | `medical-history.routes.js:3` | ✅ Fixed |
| C4 | `api.getToken()` missing from ApiClient — lab referral upload throws TypeError before fetch | `api.js` | ✅ Fixed |

### HIGH

| ID | Bug | File | Status |
|---|---|---|---|
| H1 | `booking_page.dart` not wired to `/booking-result` — result screens exist but unreachable | `booking_page.dart` | ❌ Pending |
| H2 | `auth.js:40` dead `roles` array path — `req.user.roles` is always undefined (DB returns `role` singular) | `middleware/auth.js` | ❌ Pending |
| H3 | Global rate limit 1000 req/15min too high — brute-force window | `rateLimiter.js` | ❌ Pending |
| H4 | No `/api/upload` proxy route — lab referral file upload falls back to `pending:<filename>` | Missing route | ❌ Pending |
| H5 | `followup_reminders` table populated but no worker polls it — 7-day follow-up pushes never fire | Missing worker | ❌ Pending |

### MEDIUM

| ID | Bug | File | Status |
|---|---|---|---|
| M1 | All Flutter catch blocks silent — user sees blank on API failure | All `*_page.dart` | ❌ Pending |
| M2 | `formatTime()` used in `doctor.html` but not defined in `api.js` — potential ReferenceError | `api.js` | ❌ Pending |
| M3 | Staff dashboard minimal — only schedule tab | `staff.html` | ❌ Pending |
| M4 | Hospital bed management unverified | `hospital.html` | ❌ Pending |
| M5 | ~40% Flutter strings hardcoded English — Arabic users see mixed language | Flutter pages | ❌ Pending |
| M6 | FCM tap does not deep-link to relevant screen | Flutter FCM handler | ❌ Pending |
| M7 | Helmet CSP `connectSrc` missing `https:` — may block Socket.IO on some configs | `server.js:43` | ❌ Pending |
| M8 | `api.js` cache not busted on logout — stale data on re-login with different account | `api.js:106` | ❌ Pending |

### LOW

| ID | Bug | Status |
|---|---|---|
| L1 | No Sentry / Crashlytics — production crashes invisible | ❌ Pending |
| L2 | `backend/node_modules/nodemailer` committed to git — bloats repo | ❌ Pending |
| L3 | No CSP headers on static nginx containers — only backend has Helmet | ❌ Pending |
| L4 | Auth rate limit 100/15min too high — should be 10 | ❌ Pending |
| L5 | Admin CSP blocks `cdn.tailwindcss.com` — dashboards load Tailwind from CDN | ❌ Pending |

---

## Stage 3 — Feature Recommendations

### Clinical Optimization

| Feature | Impact | Effort |
|---|---|---|
| **Followup reminder worker** | Fires 7-day push from `followup_reminders` table | Low — poll loop in `server.js` |
| **Prescription QR verification** | Pharmacy scans QR → backend verifies AES signature hash — prevents forgery | Medium |
| **Lab result AI interpretation** | Gemini pass-through on result payload → patient-readable summary | Medium |
| **EHR secure share link** | Time-limited signed token for read-only `medical_histories` subset — patient-controlled | High |
| **Smart scheduling** | Suggest 3 slots: lowest doctor load + patient history match + time proximity | High |
| **Telemedicine video room** | WebRTC room scoped per appointment, token tied to doctor+patient+appointmentId | High |

### Premium UX — Emil/taste principles applied

| Feature | Technique | Target |
|---|---|---|
| **Slot chip spring** | `spring(duration:0.4, bounce:0.2)` on selection; scale 0.95→1.0 ease-out on deselect | Flutter booking |
| **Stat card CountUp** | `TweenAnimationBuilder<int>` 0→value on tab enter, 400ms ease-out | All 6 web dashboards |
| **Per-column shimmer** | Shimmer width matches exact column layout — not full-row grey bars | All dashboard tables |
| **Timeline scrubber** | Horizontal date-range pill above medical history — filters without reload | Flutter medical_history |
| **Hero doctor avatar** | `Hero(tag: 'doctor-\${id}')` between home action card → booking → doctor detail | Flutter |
| **FCM notification slide-in** | Sonner-style stacked toasts (LIFO dismiss, swipe-to-clear) replacing 3s auto-dismiss | `api.js` |
| **Drag-to-cancel appointment** | `clip-path: inset(0 100% 0 0)` destructive strip, 2s linear hold, spring snap-back | Flutter schedule |
| **Contextual long-press tooltips** | Long-press action card → hero tooltip with 2-line desc + route preview | Flutter home |
| **Empty state illustrations** | Branded SVG (medical, teal/navy) replacing all "No data" text | All empty states |
| **Pagination cursor** | Cursor-based `?after=<id>` on appointments and medical history — 20/page | Backend + Flutter + web |

---

## Phase 1 — Zero-State Stability & Crits
> Blocking for production. Complete within 1–2 days.

| Task | File | What |
|---|---|---|
| Wire booking → result | `booking_page.dart` | On 201: `context.go('/booking-result', extra: {result: BookingResultType.success, confirmationId, doctorName, date, time})`. On 409: `slotConflict`. |
| Clean auth.js roles | `middleware/auth.js:40` | Remove `req.user.roles` branch — use `req.user.role` directly |
| Lower rate limits | `rateLimiter.js` | Global: 200/15min. Auth: 10/15min |
| File upload proxy | New `backend/routes/upload.routes.js` | `POST /api/upload` — multer → forward to file service → return `{url}` |
| Followup worker | New `backend/workers/followup.js` | Poll every 5min: `SELECT * FROM followup_reminders WHERE fire_at <= NOW() AND fired = false` → FCM push → mark fired |
| Add formatTime to api.js | `website/js/api.js` | `function formatTime(t){if(!t)return'—';const[h,m]=t.split(':');const hr=+h;return(hr>12?hr-12:hr\|\|12)+':'+(m\|\|'00')+' '+(hr>=12?'PM':'AM');}` |
| Bust cache on logout | `website/js/api.js:106` | Add `this._bust();` inside `logout()` |
| CSP connectSrc | `backend/server.js:43` | Add `'https:'` to `connectSrc` array |

---

## Phase 2 — UX Polishing & Feature Parity
> Required for beta. Complete within 3–5 days.

**Flutter:**
- Global `_ErrorState(message, onRetry)` widget — inject into every page catch block
- Booking slot chip spring animation
- Medical history date-range scrubber pill
- Hero transition: action card → doctor detail
- FCM tap → deep-link routing (route by notification `data.type`)
- Complete Arabic localization pass
- Offline banner (`SocketException` → persistent retry bar)

**Web:**
- Replace all `"—"` / `"N/A"` renders with semantic empty-state components
- Animated CountUp on all stat cards (all 6 dashboards)
- Per-column shimmer on all tables
- Staff dashboard — add task board + patient assignment tabs
- Hospital bed map — verify real data binding
- Stacked toast manager (LIFO, swipe-dismiss) in `api.js`

**Backend:**
- Cursor-based pagination on appointments + medical history
- `PUT /api/notifications/read-all` endpoint

---

## Phase 3 — High-End Feature Scaling
> Post-beta. 2–4 weeks.

- Followup reminder worker (P1.5 promoted to full service with retry logic)
- Prescription QR signing + pharmacy scanner page
- Lab result AI interpretation (Gemini layer)
- EHR secure share tokens
- Smart scheduling recommendations
- Telemedicine WebRTC room
- Sentry (Node) + Crashlytics (Flutter) integration
- Playwright E2E suite covering all 6 web dashboards
- Flutter integration tests: auth flow + booking flow
- Docker migration runner container (replaces inline psql steps)
- Remove `backend/node_modules` from git history + add to `.gitignore`

---

## Command Reference

```bash
# Read this file
cat PRODUCT_MAP.md

# Apply pending migrations manually
docker compose exec -T db psql -U medime_user -d medime_db \
  -f /opt/medime/database/migrations/007_clinical_workflow.sql

# Tail backend logs
docker compose logs -f backend

# Run full deploy
git push origin main
```
