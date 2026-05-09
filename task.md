# MediMe Development Task Tracker

## Phase 1: Database
- [x] PostgreSQL schema (users, doctors, pharmacies, hospitals, appointments, prescriptions, medications, refills, family, reports, chat, schedule, notifications, subscriptions, CRM, audit)
- [x] Seed data matching reference UI
- [x] Indexes and triggers

## Phase 2: Backend API (Node.js/Express)
- [x] Server setup with security middleware (helmet, cors, hpp, compression)
- [x] Database config with connection pool
- [x] JWT authentication with refresh tokens
- [x] Rate limiting (global, auth, chat)
- [x] Audit logging middleware
- [x] Validation middleware (Joi schemas)
- [x] Auth routes (register, login, refresh, logout)
- [x] User routes (profile, insurance, payment methods)
- [x] Doctor routes (search, detail, availability)
- [x] Appointment routes (book, list, cancel)
- [x] Medication routes (CRUD, toggle taken)
- [x] Refill order routes (create, list, status)
- [x] Family routes (members, invite, accept)
- [x] Report routes (list, detail, upload, attachments)
- [x] Chat routes (DoctorBot with Gemini 2.0, sessions, summaries)
- [x] Notification routes (list, read, mark all)
- [x] Schedule routes (daily list, toggle complete)
- [x] Admin routes (user mgmt, subscriptions, licenses, analytics, audit logs)
- [x] Pharmacy routes (orders, inventory [premium], sales [premium])
- [x] Hospital routes (info, departments, appointments, patients)
- [x] Backend Dockerfile

## Phase 3: Python File Service
- [x] FastAPI server
- [x] AES-256-CBC encryption/decryption
- [x] Cloudflare R2 integration (S3-compatible)
- [x] Upload, download, delete endpoints
- [x] File service Dockerfile

## Phase 4: Flutter Mobile App
- [x] Project config (pubspec.yaml)
- [x] App entry point with BLoC providers
- [x] Theme (matching reference UI colors)
- [x] API client with Dio + JWT auto-refresh + configurable baseUrl via --dart-define
- [x] Dependency injection (GetIt)
- [x] Router (GoRouter with shell route)
- [x] Localization (EN/AR) with full translations
- [x] Auth BLoC (login, register, logout, auto-check)
- [x] Locale BLoC (EN/AR toggle with persistence)
- [x] All repositories (auth, user, doctor, medication, schedule, chat, family, report, notification)
- [x] App shell with bottom navigation bar
- [x] Login page
- [x] Register page (multi-step)
- [x] Home page (dashboard with action grid, Lab Results card)
- [x] Schedule page (day selector + schedule cards)
- [x] Medication page (stock bars, take/untake, refill cart)
- [x] DoctorBot chat page (with Gemini AI + GDPR consent dialog)
- [x] Family care page (member list + invitations)
- [x] Booking page (specialty search + doctor cards)
- [x] Doctor detail page
- [x] Reports page (list + detail)
- [x] Lab Results page (released results with color-coded flags)
- [x] Notifications page
- [x] Profile page (insurance, payment, personal info, sign out)
- [x] Summary page (AI-generated chat summaries)

## Phase 5: Website (Legacy — replaced by Phase 8)
- [x] CSS design system
- [x] API client (JS)
- [x] Login page
- [x] Registration page (multi-step)
- [x] Admin dashboard (users, subscriptions, licenses, audit logs, analytics)
- [x] Doctor dashboard (appointments, schedule, prescriptions, CRM upsell)
- [x] Pharmacy dashboard (orders, inventory premium, sales CRM premium)
- [x] Hospital dashboard (overview, appointments, departments, patients)

## Phase 6: Docker
- [x] docker-compose.yml (PostgreSQL, Backend, File Service, Website/Nginx)
- [x] Nginx configuration (API proxy, WebSocket, security headers)
- [x] Environment template (.env.example)

## Phase 7: Lab Role (Production Addition)
- [x] database: labs, lab_tests, lab_orders, lab_order_items, lab_results, lab_result_items, hospital_labs, user_consents, data_deletion_requests tables
- [x] database: lab_order_status, lab_order_source enums; lab added to user_role enum
- [x] backend: fcm.js (Firebase Admin SDK wrapper, graceful no-op)
- [x] backend: lab.routes.js (orders, results, release, walk-in, test catalog, CRM, patient results)
- [x] backend: gdpr.routes.js (consent logging, data export, account deletion)
- [x] backend: server.js — Socket.IO JWT auth, lab/GDPR routes, Firebase init
- [x] admin routes: lab verification, subscriptions/activate, deletion requests execution (GDPR)
- [x] hospital routes: staff management (assign doctor/pharmacy/lab, list, toggle active)
- [x] appointments: POST /refer-lab endpoint (doctor creates lab referral)
- [x] reports: prescriptions CRUD (doctor creates, doctor/patient list)
- [x] refills: FCM fire-and-forget after pharmacy notifications
- [x] validation: lab role in register schema, labOrder/labResult/labReferral/gdprConsent schemas
- [x] auth: lab registration branch
- [x] seed.sql: all demo accounts removed; admin auto-provisioned from env

## Phase 8: Two-Website Architecture
- [x] website-provider/: public marketing homepage
- [x] website-provider/: login.html (blocks admin + non-provider roles)
- [x] website-provider/: register.html (Lab option + labName field)
- [x] website-provider/: dashboard/doctor.html (patients, prescriptions, lab referrals, CRM, profile)
- [x] website-provider/: dashboard/pharmacy.html (orders, inventory, sales CRM, profile)
- [x] website-provider/: dashboard/lab.html (orders, results upload, test catalog, CRM, profile)
- [x] website-provider/: dashboard/hospital.html (overview, departments, patients, staff management, profile)
- [x] website-admin/: standalone admin portal (no register link, red restricted banner)
- [x] website-admin/: dashboard/admin.html (analytics, users, subscriptions/activate, labs, licenses, GDPR, audit logs)
- [x] nginx-provider.conf (serves website-provider, proxies /api + socket.io)
- [x] nginx-admin.conf (stricter headers, IP allowlist comments, serves website-admin)
- [x] docker-compose.yml: two website services (ports 3001, 3002), Firebase env vars added

## Phase 9: Flutter Production Readiness
- [x] main.dart: Firebase.initializeApp (graceful try/catch)
- [x] FcmService (lib/core/services/fcm_service.dart): permission, local notifications, background handler, token registration + refresh
- [x] SocketService (lib/core/network/socket_service.dart): authenticated Socket.IO with JWT handshake auth
- [x] api_client.dart: configurable baseUrl via --dart-define=API_BASE_URL
- [x] lab_results_page.dart: released lab results with color-coded flags (critical=red, low=orange, normal=green)
- [x] GDPR consent dialog in DoctorBot (checks SharedPreferences, logs to /api/gdpr/consent)
- [x] Lab Results route added to app_router.dart
- [x] Lab Results card added to home_page.dart action grid
- [x] SocketService registered in service_locator.dart
- [ ] google-services.json — manual step: download from Firebase Console (see FIREBASE_SETUP.md)
- [ ] GoogleService-Info.plist — manual step: add via Xcode (see FIREBASE_SETUP.md)
- [ ] firebase_options.dart — manual step: run `flutterfire configure` (see FIREBASE_SETUP.md)

## Phase 10: Security Hardening
- [x] .env.example sanitized (all real credentials replaced with placeholders)
- [x] Socket.IO JWT authentication (unauthenticated room-joining fixed)
- [x] Demo accounts removed from seed.sql
- [x] Admin blocked from medical records (no prescriptions/reports/chat/lab results in admin routes)
- [x] GDPR consent logging, data export, account deletion (30-day queue + anonymization)
- [x] FCM fire-and-forget in all notification-creating routes
- [x] Admin portal separated from provider portal (two distinct sites, two nginx services)
- [x] Admin login blocks non-admin roles
- [x] Provider login blocks admin role (shows "use Admin Portal" message)
