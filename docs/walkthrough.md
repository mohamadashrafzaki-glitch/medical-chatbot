# MediMe Platform — Development Walkthrough

## Overview

The MediMe platform is fully production-ready across 10 development phases. The project lives at:

📁 `C:\Users\moham\.gemini\antigravity\scratch\medime\`

---

## Architecture

```mermaid
graph TB
    subgraph "Mobile App (Flutter)"
        APP[MediMe App]
    end
    subgraph "Provider Portal (website-provider :3001)"
        HOME[Public Homepage]
        PROV[Doctor / Pharmacy / Lab / Hospital Dashboards]
    end
    subgraph "Admin Portal (website-admin :3002)"
        ADMIN[Admin Dashboard — Restricted]
    end
    subgraph "Docker Stack"
        NGINX_P[Nginx Provider :3001]
        NGINX_A[Nginx Admin :3002]
        API[Node.js Backend :3000]
        FS[Python File Service :8000]
        DB[(PostgreSQL :5432)]
    end
    subgraph "External Services"
        GEMINI[Google Gemini 2.0]
        R2[Cloudflare R2]
        FCM[Firebase FCM]
    end

    APP --> API
    HOME --> NGINX_P --> API
    PROV --> NGINX_P
    ADMIN --> NGINX_A --> API
    API --> DB
    API --> FS
    API --> GEMINI
    API --> FCM
    FS --> R2
```

---

## Phase 1: Database

#### [schema.sql](database/schema.sql)
- **45+ tables** covering all entities: users, doctors, hospitals, pharmacies, **labs**, appointments, prescriptions, medications, refill orders, family members, reports, chat sessions, schedule items, notifications, subscriptions, CRM data, audit logs, **lab orders/results**, **hospital staff assignments**, **user consents**, **data deletion requests**
- **15 enum types** including `lab_order_status`, `lab_order_source`
- `user_role` enum includes: `patient`, `doctor`, `hospital`, `pharmacy`, **`lab`**, `admin`
- **Encrypted fields** marked with `_encrypted` suffix on sensitive columns
- **Indexes** on all foreign keys and frequently queried columns
- **Auto-update triggers** on `updated_at` timestamps

#### [seed.sql](database/seed.sql)
- **All demo accounts removed** — no hardcoded credentials anywhere
- Admin is auto-provisioned on backend startup from `ADMIN_EMAIL` / `ADMIN_PASSWORD` env vars

---

## Phase 2: Backend API

#### [server.js](backend/server.js)
Express server with Helmet, CORS, HPP, compression, Morgan logging, **Firebase Admin SDK init**, and **authenticated Socket.IO** (JWT middleware on every socket connection).

#### 17 Route Modules:

| Route | File | Key Features |
|-------|------|-------------|
| Auth | [auth.routes.js](backend/routes/auth.routes.js) | Register (all 6 roles), login, token refresh, logout |
| Users | [users.routes.js](backend/routes/users.routes.js) | Profile CRUD, insurance, payment methods, FCM token |
| Doctors | [doctors.routes.js](backend/routes/doctors.routes.js) | Search, filter, detail, availability slots |
| Appointments | [appointments.routes.js](backend/routes/appointments.routes.js) | Book, list, cancel, **doctor→lab referral** |
| Medications | [medications.routes.js](backend/routes/medications.routes.js) | CRUD, toggle taken, medication logging |
| Refills | [refills.routes.js](backend/routes/refills.routes.js) | Order creation, pharmacy notifications via Socket.IO + **FCM** |
| Family | [family.routes.js](backend/routes/family.routes.js) | Members, invitations with secure tokens |
| Reports | [reports.routes.js](backend/routes/reports.routes.js) | List, detail, file upload via Python service, **prescription CRUD** |
| Chat | [chat.routes.js](backend/routes/chat.routes.js) | **Gemini 2.0 Flash** DoctorBot, session management, AI summarization |
| Notifications | [notifications.routes.js](backend/routes/notifications.routes.js) | List, read, mark all, delete |
| Schedule | [schedule.routes.js](backend/routes/schedule.routes.js) | Daily schedule, toggle completion |
| Admin | [admin.routes.js](backend/routes/admin.routes.js) | User management, subscriptions/activate, license verification (all 4 types), **labs list**, **GDPR deletion**, audit logs |
| Pharmacy | [pharmacy.routes.js](backend/routes/pharmacy.routes.js) | Orders, inventory + sales CRM (premium) |
| Hospital | [hospital.routes.js](backend/routes/hospital.routes.js) | Info, departments, appointments, patients, **staff management** |
| **Lab** | [lab.routes.js](backend/routes/lab.routes.js) | Orders (all sources), status workflow, results upload, patient release, test catalog, CRM (premium) |
| **GDPR** | [gdpr.routes.js](backend/routes/gdpr.routes.js) | Consent logging, data export (Art.20), account deletion (Art.17) |
| FCM Utility | [utils/fcm.js](backend/utils/fcm.js) | Firebase Admin SDK wrapper, fire-and-forget push, graceful no-op |

#### Security Stack:
- JWT + refresh tokens with SHA-256 hashing
- bcrypt password hashing (12 rounds)
- Account lockout after 5 failed attempts
- Rate limiting (global, auth, chat)
- RBAC middleware
- Audit logging on sensitive operations
- **Socket.IO JWT authentication** — every socket connection verified before joining rooms
- **Admin cannot access medical records** — prescriptions, lab results, chat messages, reports excluded from all admin endpoints
- Correlation IDs

---

## Phase 3: Python File Service

#### [main.py](file-service/main.py)
- **AES-256-CBC** encryption with PKCS7 padding
- **Cloudflare R2** upload/download via S3-compatible boto3 client
- Endpoints: `/upload`, `/download`, `/delete`

---

## Phase 4: Flutter Mobile App

#### Core Architecture:
- **State Management:** Flutter BLoC (auth, locale)
- **Navigation:** GoRouter with ShellRoute for bottom nav
- **DI:** GetIt service locator
- **Networking:** Dio with JWT auto-refresh interceptor, **configurable baseUrl via `--dart-define`**
- **Storage:** flutter_secure_storage for tokens
- **Push Notifications:** Firebase Cloud Messaging + flutter_local_notifications
- **Socket.IO:** Authenticated with JWT handshake auth token

#### 14 Pages:

| Page | Description |
|------|------------|
| Login | Gradient background, BLoC integration |
| Register | 3-step wizard (type → credentials → personal info) |
| Home | Dashboard with alert card, next appointment, 8-item action grid (incl. Lab Results) |
| Schedule | Horizontal day selector, colored schedule cards with toggle |
| Medication | Stock progress bars, take/untake toggle, refill cart with bottom sheet |
| DoctorBot | Chat bubbles, **GDPR consent dialog** on first use, Gemini AI backend |
| Booking | Specialty search, doctor cards with pricing and availability |
| Doctor Detail | Profile, education, fellowship, book button |
| Reports | List with colored left borders, detail with treatment plan |
| **Lab Results** | Released results with color-coded flags (critical=red, low=orange, normal=green) |
| Family | Member list with avatars, invitation dialog |
| Notifications | Colored icons, dismiss-to-read, mark all |
| Profile | Insurance, payment methods, personal info, sign out |
| Summary | AI-generated chat summaries with symptoms/recommendations/alerts |

#### Firebase Setup:
See [FIREBASE_SETUP.md](FIREBASE_SETUP.md) for complete step-by-step guide.
Three files require manual generation after Firebase project creation:
- `android/app/google-services.json`
- `ios/Runner/GoogleService-Info.plist`
- `lib/firebase_options.dart` (via `flutterfire configure`)

---

## Phase 5: Two-Website Architecture

### Provider Portal — `website/` deployed to `website-provider` container (port 3001)

**Public homepage** (`index.html`) with:
- Hero section with download CTAs
- Feature cards (Patients / Doctors / Pharmacies / Labs & Hospitals)
- How-it-works steps
- Provider login button

**Protected dashboards** (role-gated, admin blocked at login):

| Dashboard | Features |
|-----------|----------|
| [Doctor](website/dashboard/doctor.html) | Overview, appointments, patients, prescriptions, lab referrals, CRM (premium), profile |
| [Pharmacy](website/dashboard/pharmacy.html) | Overview, orders pipeline, inventory (premium), sales CRM (premium), profile |
| [Lab](website/dashboard/lab.html) | Orders (with workflow buttons), results upload + patient release, test catalog (premium), CRM (premium), profile |
| [Hospital](website/dashboard/hospital.html) | Overview, appointments, departments, patients, **staff management** (assign/toggle doctor/pharmacy/lab), profile |

### Admin Portal — `website/` deployed to `website-admin` container (port 3002)

Completely separate site — no register link, "Restricted Access" red banner:

| Section | Features |
|---------|---------|
| Analytics | Total users by role, appointment counts, order counts, revenue |
| Users | Search/filter/activate/deactivate all roles including lab |
| Subscriptions | Activate/upgrade subscription for any user |
| Labs | List all labs, license verification, subscription tier |
| Licenses | Verify/reject doctor/hospital/pharmacy/lab licenses |
| GDPR Requests | View deletion requests, execute anonymization with double-confirm |
| Audit Logs | Full audit trail with pagination |

**Admin never sees:** prescriptions, lab results, chat messages, reports content.

---

## Phase 6: Docker Deployment

#### [docker-compose.yml](docker-compose.yml)

| Service | Image | Port | Notes |
|---------|-------|------|-------|
| db | postgres:16-alpine | 5432 | Auto-initializes schema + seed |
| backend | Custom (Node 20) | 3000 | Firebase env vars, health check |
| file-service | Custom (Python 3.12) | 8000 | R2 + AES-256 encryption |
| **website-provider** | nginx:alpine | **3001** | Public homepage + provider dashboards |
| **website-admin** | nginx:alpine | **3002** | Admin-only portal, stricter headers |

---

## How to Run

```bash
# 1. Copy and configure environment
cp .env.example .env
# Required: DB_PASSWORD, JWT_SECRET, JWT_REFRESH_SECRET, GEMINI_API_KEY
# Required: ADMIN_EMAIL, ADMIN_PASSWORD
# Required: R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, AES_ENCRYPTION_KEY
# Optional: FIREBASE_PROJECT_ID, FIREBASE_PRIVATE_KEY, FIREBASE_CLIENT_EMAIL (for push notifications)

# 2. Start everything
docker compose up -d --build

# 3. Access
# Provider Portal:  http://localhost:3001
# Admin Portal:     http://localhost:3002
# API:              http://localhost:3000/api/health
# File Service:     http://localhost:8000/health

# 4. Flutter app
cd medime_app
flutter pub get
flutter run                                          # Android emulator (uses 10.0.2.2:3000)
flutter run --dart-define=API_BASE_URL=http://localhost:3000/api  # iOS simulator
```

**Admin credentials:** set `ADMIN_EMAIL` and `ADMIN_PASSWORD` in `.env` — the backend provisions the admin account automatically on first startup. Login at `http://localhost:3002`.

---

## Additional Guides

| Guide | Description |
|-------|-------------|
| [FIREBASE_SETUP.md](FIREBASE_SETUP.md) | Complete Firebase setup from zero — FCM push notifications |
| [DOMAIN_SETUP.md](DOMAIN_SETUP.md) | Cheap domain registrars, Cloudflare CDN, HTTPS/Let's Encrypt |
| [MOBILE_TESTING.md](MOBILE_TESTING.md) | Android APK/Play Store, iOS TestFlight, local dev URLs |

---

> [!IMPORTANT]
> Before production deployment:
> 1. Generate secure keys: `openssl rand -hex 32` for JWT_SECRET, AES_ENCRYPTION_KEY
> 2. Configure real Cloudflare R2 credentials
> 3. Set up Gemini API key
> 4. Configure Firebase (see FIREBASE_SETUP.md)
> 5. Enable HTTPS (see DOMAIN_SETUP.md)
> 6. Restrict admin portal to office/VPN IPs (nginx-admin.conf)
> 7. Run regional compliance audit (HIPAA for US patients, GDPR for EU patients)
