# Backend API — Open Items

## Testing & Coverage
- [ ] Enforce Jest `--coverageThreshold` of 80% across all route files — `backend/coverage/` shows gaps; add to `package.json` jest config
- [ ] Add Jest tests for `utils/mailer.js` — mock Resend HTTP; verify email body, recipient, error handling when Resend API is unreachable
- [ ] Add Jest test for `utils/initAdmin.js` startup behavior — what happens if `ADMIN_EMAIL` changes between restarts?
- [ ] Add test for AES column-decryption roundtrip in `utils/crypto.js` — currently exercised only via security spec, not unit-tested

## Security & Auth
- [ ] CORS allowlist in `server.js:56` is hardcoded — move allowed origins to `CORS_ORIGINS` env var; validate against whitelist at startup
- [ ] `utils/realtime.js` call sites — audit all direct `req.app.get('io')` usage in routes; confirm all go through the helper (cross-ref notifications tentacle)
- [ ] Document `premium.js` middleware chain order in CONTEXT — which routes apply it and in what sequence with `authenticate` + `authorize`

## API Surface
- [ ] `PUT /api/admin/users/:id/permissions` writes `admin_permissions` JSONB with no JSON schema validation — add Joi schema to `middleware/validation.js`
- [ ] `POST /api/appointments/book` double-booking guard uses `SELECT ... FOR UPDATE` — add load test verifying lock holds under concurrency (cross-ref qa-testing tentacle)
- [ ] Review all 20 route files for consistent error response shape `{ error, code? }` — no stack traces in prod path

## Observability
- [ ] No structured logging in route handlers — `console.log` blocked per convention, but no replacement logger (pino/winston) configured; add structured logger
- [ ] `backend/workers/followup.js` has no observability — add counter for fired reminders and errors; expose via health endpoint or metrics

## Legal & Compliance
- [ ] **Cookie consent not persisted server-side** — `gdpr.routes.js` records GDPR consent but has no endpoint for cookie-specific consent; add `POST /api/gdpr/cookie-consent` storing `{ user_id, categories_accepted, timestamp, ip }` to support audit trail (cross-ref database tentacle for `cookie_consents` table)
- [ ] **GDPR erasure 30-day window** — `DELETE /api/gdpr/delete` documents a 30-day retention window but no worker enforces the final wipe; add a scheduled worker or cron to purge retained data after the window
- [ ] **Audit log 2-year retention** — `privacy.html:181` states 2-year audit log retention but no purge job exists for `audit_logs` rows older than 2 years; implement cleanup in `followup.js` worker or a dedicated audit-retention worker
