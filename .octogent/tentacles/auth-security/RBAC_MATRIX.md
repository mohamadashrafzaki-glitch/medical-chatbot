# RBAC Matrix

Role enum (PostgreSQL): `superadmin | admin | doctor | hospital | pharmacy | lab | staff | patient`

## Route-level access

| Route module | Allowed roles |
|---|---|
| `POST /api/auth/login` | public |
| `POST /api/auth/register` | public (patient only; provider self-reg blocked) |
| `GET /api/auth/check-email` | public |
| `POST /api/auth/forgot-password` | public |
| `POST /api/auth/reset-password` | public (token-gated) |
| `POST /api/auth/refresh` | public (refresh-token-gated) |
| `POST /api/auth/mfa/setup` | all authenticated |
| `POST /api/auth/mfa/verify` | all authenticated |
| `POST /api/auth/logout` | all authenticated |
| `GET /api/appointments` | doctor, hospital, lab, pharmacy, staff, patient |
| `POST /api/appointments/book` | patient |
| `PUT /api/appointments/:id/status` | doctor, admin |
| `PUT /api/appointments/:id/complete-visit` | doctor |
| `GET /api/users` | admin |
| `PUT /api/users/:id` | admin, self |
| `GET /api/doctors` | patient, admin, hospital |
| `GET /api/hospital` | admin, hospital |
| `GET /api/pharmacy` | admin, pharmacy |
| `GET /api/lab` | admin, lab |
| `GET /api/staff` | admin, hospital |
| `GET /api/medications` | all authenticated |
| `POST /api/medications` | pharmacy |
| `GET /api/refills` | patient, pharmacy |
| `POST /api/refills` | patient |
| `GET /api/chat` | patient |
| `POST /api/chat` | patient |
| `GET /api/reports` | admin, doctor |
| `GET /api/schedule` | doctor, patient |
| `GET /api/notifications` | all authenticated |
| `GET /api/family` | patient |
| `GET /api/gdpr/*` | all authenticated (own data only) |
| `GET /api/admin/*` | admin |
| `PUT /api/admin/users/:id/permissions` | admin (superadmin email only for ACM) |
| `POST /api/upload` | all authenticated |
| `GET /api/medical-history` | patient |
| `GET /api/crm/*` | doctor, lab, pharmacy, hospital (premium tier required) |
| `GET /api/waitlist` | admin, hospital |

## Web portal access (Origin/Referer gate in `auth.routes.js`)

| Origin | Allowed roles |
|---|---|
| `admin.medime.dev` | admin |
| `provider.medime.dev` | doctor, hospital, pharmacy, lab, staff |
| Mobile app (no Origin) | patient + all provider roles |

Patients hitting any web portal at login receive HTTP 403: `"Patient access is restricted to the MediMe mobile application."`

## Sub-admin ACM (Access Control Matrix)

Super-admin (`ADMIN_EMAIL` env) can toggle per-tab access for other admin accounts via `PUT /api/admin/users/:id/permissions { tab, enabled }`. Stored in `users.admin_permissions JSONB`. Applied in `admin.html` `loadAccessControl()` on login.

Tabs gated by ACM (9 total): Users, Appointments, Doctors, Hospitals, Pharmacies, Labs, Reports, License, Analytics.
