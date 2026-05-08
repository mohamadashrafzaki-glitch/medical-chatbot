# MediMe Platform — Development Walkthrough

## Overview

The MediMe platform is now fully built across all 6 development phases. The project lives at:

📁 `C:\Users\moham\.gemini\antigravity\scratch\medime\`

---

## Architecture

```mermaid
graph TB
    subgraph "Mobile App (Flutter)"
        APP[MediMe App]
    end
    subgraph "Admin Website (HTML/CSS/JS)"
        WEB[Admin Portal]
    end
    subgraph "Docker Stack"
        NGINX[Nginx Reverse Proxy]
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
    WEB --> NGINX --> API
    API --> DB
    API --> FS
    API --> GEMINI
    API --> FCM
    FS --> R2
```

---

## Phase 1: Database

#### [schema.sql](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/database/schema.sql)
- **35+ tables** covering all entities: users, doctors, hospitals, pharmacies, appointments, prescriptions, medications, refill orders, family members, reports, chat sessions, schedule items, notifications, subscriptions, CRM data, and audit logs
- **13 enum types** for type safety
- **Encrypted fields** marked with `_encrypted` suffix on sensitive columns (emergency contacts, allergies, payment tokens)
- **Indexes** on all foreign keys and frequently queried columns
- **Auto-update triggers** on `updated_at` timestamps

#### [seed.sql](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/database/seed.sql)
- **Note:** Demo users and placeholder data have been removed for security and to allow for a clean initialization.
- The admin user is now automatically provisioned by the backend on startup using credentials from `.env`.

---

## Phase 2: Backend API

#### [server.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/server.js)
Express server with Helmet, CORS, HPP, compression, Morgan logging, Socket.IO for real-time notifications, and graceful shutdown.

#### 14 Route Modules:
| Route | File | Key Features |
|-------|------|-------------|
| Auth | [auth.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/auth.routes.js) | Register, login (with account locking), token refresh, logout |
| Users | [users.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/users.routes.js) | Profile CRUD, insurance, payment methods, FCM token |
| Doctors | [doctors.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/doctors.routes.js) | Search, filter, detail, availability slots |
| Appointments | [appointments.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/appointments.routes.js) | Book, list, cancel with auto-scheduling and insurance calc |
| Medications | [medications.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/medications.routes.js) | CRUD, toggle taken, medication logging |
| Refills | [refills.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/refills.routes.js) | Order creation, pharmacy notifications via Socket.IO |
| Family | [family.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/family.routes.js) | Members, invitations with secure tokens |
| Reports | [reports.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/reports.routes.js) | List, detail, file upload via Python service |
| Chat | [chat.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/chat.routes.js) | **Gemini 2.0 Flash** DoctorBot with medical system prompt, session management, AI summarization |
| Notifications | [notifications.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/notifications.routes.js) | List, read, mark all, delete |
| Schedule | [schedule.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/schedule.routes.js) | Daily schedule, toggle completion |
| Admin | [admin.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/admin.routes.js) | User management, subscriptions, license verification, analytics, audit logs |
| Pharmacy | [pharmacy.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/pharmacy.routes.js) | Orders (basic), inventory + sales CRM (premium) |
| Hospital | [hospital.routes.js](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/backend/routes/hospital.routes.js) | Info, departments, appointments, patients |

#### Security Stack:
- JWT + refresh tokens with SHA-256 hashing
- bcrypt password hashing (12 rounds)
- Account lockout after 5 failed attempts
- Rate limiting (global, auth, chat)
- RBAC middleware
- Audit logging on sensitive operations
- Correlation IDs
- **Automated Admin Initialization:** The `initAdmin.js` script securely provisions the superadmin account using `ADMIN_EMAIL` and `ADMIN_PASSWORD` environment variables on server boot.

---

## Phase 3: Python File Service

#### [main.py](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/file-service/main.py)
- **AES-256-CBC** encryption with PKCS7 padding
- **Cloudflare R2** upload/download via S3-compatible boto3 client
- Encrypted metadata stored alongside files (IV, original name)
- Endpoints: `/upload`, `/download`, `/delete`

---

## Phase 4: Flutter Mobile App

#### Core Architecture:
- **State Management:** Flutter BLoC (auth, locale)
- **Navigation:** GoRouter with ShellRoute for bottom nav
- **DI:** GetIt service locator
- **Networking:** Dio with JWT auto-refresh interceptor
- **Storage:** flutter_secure_storage for tokens

#### 13 Pages:
| Page | Description |
|------|------------|
| Login | Gradient background, demo credentials, BLoC integration |
| Register | 3-step wizard (type → credentials → personal info) |
| Home | Dashboard with alert card, next appointment, 7-item colored action grid |
| Schedule | Horizontal day selector, colored schedule cards with toggle |
| Medication | Stock progress bars, take/untake toggle, refill cart with bottom sheet |
| DoctorBot | Chat bubbles, typing indicator, Gemini AI backend |
| Booking | Specialty search, doctor cards with pricing and availability |
| Doctor Detail | Profile, education, fellowship, book button |
| Reports | List with colored left borders, detail with treatment plan |
| Family | Member list with avatars, invitation dialog |
| Notifications | Colored icons, dismiss-to-read, mark all |
| Profile | Insurance, payment methods, personal info, sign out |
| Summary | AI-generated chat summaries with symptoms/recommendations/alerts |

#### Localization:
Full **English** and **Arabic** translations with RTL support and persistent language preference.

---

## Phase 5: Admin Website

#### 4 Role-Based Dashboards:

| Dashboard | Features |
|-----------|----------|
| [Admin](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/website/dashboard/admin.html) | Analytics overview, user management (search/filter/activate/deactivate), subscription management (upgrade/downgrade), audit logs |
| [Doctor](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/website/dashboard/doctor.html) | Today's schedule, appointment management with status tabs, prescription creation, Premium CRM upsell |
| [Pharmacy](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/website/dashboard/pharmacy.html) | Order fulfillment pipeline (pending → processing → shipped → delivered), Premium inventory & sales CRM upsell |
| [Hospital](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/website/dashboard/hospital.html) | Department management, appointment overview, patient records |

#### CRM Tier Logic:
- **Basic (Free):** Receive app orders/requests only
- **Premium ($49.99/mo):** Full CRM — inventory management, revenue tracking, patient management, sales analytics

---

## Phase 6: Docker Deployment

#### [docker-compose.yml](file:///C:/Users/moham/.gemini/antigravity/scratch/medime/docker-compose.yml)

| Service | Image | Port | Notes |
|---------|-------|------|-------|
| db | postgres:16-alpine | 5432 | Auto-initializes schema |
| backend | Custom (Node 20) | 3000 | Health check on `/api/health`, builds with `npm install` |
| file-service | Custom (Python 3.12) | 8000 | Health check on `/health` |
| website | nginx:alpine | 3001 | Reverse proxy to backend |

---

## How to Run

```bash
# 1. Copy and configure environment
cp .env.example .env
# Edit .env with your Gemini API key, R2 credentials, ADMIN_EMAIL, and ADMIN_PASSWORD

# 2. Start everything
docker compose up -d --build

# 3. Access
# Website: http://localhost:3001
# API: http://localhost:3000/api/health
# File Service: http://localhost:8000/health
# Login using the admin credentials defined in your .env file!

# 4. Flutter app
cd medime_app
flutter pub get
flutter run
```

> [!IMPORTANT]
> Before production deployment, you must:
> 1. Generate secure JWT and AES keys (`openssl rand -hex 32`)
> 2. Configure real Cloudflare R2 credentials
> 3. Set up a Gemini API key
> 4. Enable TLS/HTTPS
> 5. Perform a regional compliance audit (HIPAA/GDPR)
