# Auth & Security — Open Items

- [x] Audit all `requireRole()` / `authorize()` call sites across all 20 routes — confirm no route is missing an auth gate
- [x] Add security spec for MFA bypass scenarios (e.g., replaying a used TOTP code)
- [x] Add spec for refresh token revocation — verify refresh fails after logout
- [x] Add spec for account lock — 5 failed logins → subsequent attempt returns 423 or 401 with lock message
- [x] Document RBAC matrix in `RBAC_MATRIX.md` — every route mapped to required role(s); too large for CONTEXT alone
- [x] Verify patient-vs-web 403 block is exercised by a Playwright or Jest spec (currently manual-only per CLAUDE.md)
- [x] Review `password_reset_tokens` table expiry — confirm tokens expire and are cleaned up after use
- [x] Add rate limit test for `/api/auth/login` endpoint (brute-force protection)
