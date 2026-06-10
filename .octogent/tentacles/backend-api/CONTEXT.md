# Backend API

Express/Socket.IO server: 20 route modules, JWT+RBAC, post-visit clinical dispatcher.

## Scope
- `backend/server.js` â€” Express + Socket.IO bootstrap (helmet CSP, HPP, compression, morgan, global rate limiter, graceful shutdown)
- `backend/routes/*.routes.js` â€” 21 modules mounted at `/api/<name>`: auth, users, appointments, doctors, hospital, pharmacy, lab, staff, medications, refills, chat (DoctorBot/Gemini), reports, schedule, notifications, family, gdpr, admin, upload, medical-history, crm, patient-registration
- `backend/middleware/` â€” `auth.js` (JWT + role gate), `audit.js`, `errorHandler.js`, `rateLimiter.js`, `validation.js` (Joi schemas), `premium.js` (CRM subscription gate â€” queries `subscriptions` table for `tier = 'premium' AND is_active = true`; returns 403 `PREMIUM_REQUIRED` otherwise)
- `backend/config/` â€” `database.js` (pg Pool)
- `backend/utils/` â€” `cors.js`, `crypto.js`, `fcm.js`, `fieldEncryption.js` (field-level AES for patient-registration), `initAdmin.js`, `jwt.js`, `logger.js` (structured logger), `mailer.js` (Resend HTTP, NOT SMTP), `mfa.js` (speakeasy TOTP), `realtime.js` (Socket.IO emit helper)
- `backend/workers/followup.js` â€” 5-min poll of `followup_reminders` â†’ FCM push
- `backend/__tests__/` â€” Jest + supertest; 40+ test files covering routes, middleware, workers, utils, migrations, scripts. Run: `cd backend && npm test`
- `backend/tests/security/` â€” security regression specs (jwt-tampering, path-traversal, rbac, upload-encryption, column-encryption, mfa-bypass, etc). Run: `npm run test:security`. **Owned by auth-security tentacle.**

## Key Decisions
- **JWT shape**: short-lived access + SHA-256-hashed refresh stored in `users.refresh_token_hash`. `authenticate` middleware emits `code: 'TOKEN_EXPIRED'` on expiry so clients trigger refresh (`middleware/auth.js:28`).
- **RBAC factory**: `authorize(...allowedRoles)` returns Express middleware. Routes pair `authenticate` then `authorize('doctor', ...)`. No global role check.
- **Post-visit dispatcher** (`PUT /api/appointments/:id/complete-visit`): one endpoint writes `medical_histories`, creates `referrals` and/or `followup_reminders`, fires FCM and Socket.IO `referral_result_ready`.
- **Double-booking guard**: `POST /api/appointments/book` runs `SELECT ... FOR UPDATE` in a transaction; relies on partial unique index `idx_appointments_no_double_book` from migration 007. Catch block checks `err.code === '23505'` explicitly â†’ 409; other errors fall through to error middleware.
- **Patient/web split**: `auth.routes.js` checks Origin/Referer â€” patient role hitting web portals gets 403. Mobile (no Origin header) passes.
- **Socket.IO bridge**: `app.set('io', io)`; routes pull `req.app.get('io')` to emit `new_notification`, `refill_update`, `referral_result_ready`.
- **Admin auto-provision**: `utils/initAdmin.js` runs at startup using `ADMIN_EMAIL` / `ADMIN_PASSWORD`.
- **Mailer**: Resend HTTP (DigitalOcean blocks outbound SMTP).
- **Sub-admin ACL** (migration 009): `users.admin_permissions` JSONB; `PUT /api/admin/users/:id/permissions` toggles `{ tab, enabled }`.
- **`requirePremium` middleware chain**: Applied only to `crm.routes.js` (mounted at `/api/crm`). All CRM routes go through three router-level `use` calls in sequence:
  1. `authenticate` â€” verifies JWT, attaches `req.user`
  2. `authorize('doctor', 'lab', 'pharmacy', 'hospital')` â€” role gate; rejects non-CRM roles with 403
  3. `requirePremium` â€” checks `subscriptions` table (`tier = 'premium' AND is_active = true`); returns 403 `PREMIUM_REQUIRED` if not found
  No other route file uses `requirePremium`. The subscription check runs after auth so `req.user.id` is available for the DB query.

## Conventions
- Each route file starts with `router.use(authenticate)` then per-route `authorize(...)`. Public routes (login, register, forgot-password) declared above `router.use(authenticate)` in `auth.routes.js`.
- Joi schemas in `middleware/validation.js` exported as `schemas.<name>`; route uses `validate(schemas.<name>)`.
- Encrypted columns use `_encrypted` suffix; AES-256-CBC applied in `utils/crypto.js` before insert, decrypted on select.
- Multi-statement work uses `pool.connect()` + `BEGIN`/`COMMIT`/`ROLLBACK`; never raw `query` for transactions.
- Error responses: `{ error: string, code?: string }`. No stack traces in prod.
- `console.log` allowed only in workers and `initAdmin.js`; never in request handlers.
- CORS allowlist hardcoded in `server.js:56` â€” provider/admin/www subdomains only.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:backend-patterns`
- `ecc:code-review`
- `ecc:security-review`
- `ecc:api-design`
- `ecc:error-handling`
- `ecc:tdd-workflow`
- `applying-sql-migrations`
- `deploying-over-ssh`
<!-- octogent:suggested-skills:end -->
