# Todo

- [x] Add Jest integration tests for `PUT /api/appointments/:id/complete-visit` covering all four `nextAction` branches (none/followup/lab/xray); verify `medical_histories` + `referrals` + `followup_reminders` rows
- [x] Backfill Joi `schemas` for routes still using inline req.body checks (`refills.routes.js`, `notifications.routes.js`, `family.routes.js`)
- [x] Replace 5-min `setInterval` in `workers/followup.js` with per-row scheduled timer or cron; add structured logger
- [x] Add per-route rate limits (separate buckets for `/auth/login` brute-force vs `/api/chat` token-cost vs general) — currently only `globalRateLimiter`
- [x] Audit `_encrypted` columns: verify every read decrypts and every write encrypts; add Jest round-trip test in `tests/security/upload-encryption.spec.js` pattern
- [ ] Generate OpenAPI/Swagger for 19 route modules so mobile + web clients share a typed contract
- [x] Extract Socket.IO emit calls into `utils/realtime.js` so handlers don't repeat `req.app.get('io').to(userId).emit(...)`
- [x] Wire `audit.js` middleware onto every state-changing route (POST/PUT/DELETE) — currently inconsistent
