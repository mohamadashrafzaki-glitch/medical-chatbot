# Auth & Security — Open Items

## Security Gaps (discovered via root RBAC_MATRIX.md audit — untracked until now)
- [x] **CRITICAL: `/api/admin` missing role gate** — fixed: `router.use(authorize('admin'))` after the two mixed-role routes; per-route `authorize` on `GET /users` and `POST /create-user`.
- [x] **MEDIUM: `GET /api/reports/:id` no ownership check** — fixed: `AND r.patient_id = $2` / `AND r.doctor_id = $2` ownership clause added; admin gets unrestricted access.
- [x] **MEDIUM: Chat session ownership** — fixed: `POST /sessions/:id/summarize` now does `SELECT … WHERE id = $1 AND patient_id = $2` before reading messages; `GET /sessions/:id/messages` was already gated. IDOR test added to `rbac.spec.js`.

## Scaling
- [x] Redis-backed TOTP replay guard — `backend/config/redis.js` singleton + `verifyTotp` async with `SET NX PX 90000`; falls back to in-process Map when `REDIS_URL` unset.
