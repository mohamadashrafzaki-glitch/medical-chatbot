# Auth & Security

JWT access-control stack, MFA (TOTP), account lockout, and security regression tests.

## Scope

### Core auth mechanisms
- `backend/middleware/auth.js` â€” `authenticate` (JWT verify â†’ DB active-user lookup; emits `code: 'TOKEN_EXPIRED'` on expiry) + `authorize(...roles)` factory (403 on role mismatch)
- `backend/utils/jwt.js` â€” token generation and hashing: `generateAccessToken` (15 min default), `generateRefreshToken` (7 day default, SHA-256 hashed before DB storage), `hashToken`, `generateMfaToken` / `verifyMfaToken` (intermediate `mfa_pending` JWT, 5 min TTL), `hashPassword` / `comparePassword` (bcrypt cost 12)
- `backend/utils/mfa.js` â€” speakeasy TOTP: `generateTotpSecret`, `encryptSecret` / `decryptSecret` (AES-256-CBC using `AES_ENCRYPTION_KEY`), `verifyTotp` async (window=1 step), TOTP replay guard (Redis `SET NX PX 90000` when `REDIS_URL` set; falls back to in-process `_usedCodes` Map)
- `backend/config/redis.js` â€” singleton `getRedisClient()`: returns `null` when `REDIS_URL` unset; `lazyConnect + enableOfflineQueue:false` so a missing Redis never blocks the process

### Account lock (in `backend/routes/auth.routes.js` login handler)
- 5 failed password attempts â†’ `locked_until = NOW() + 15 min` â†’ HTTP 423
- Reset on successful login: `failed_login_attempts = 0, locked_until = NULL`
- Also reset on successful password-change (`PUT /api/auth/reset-password`)
- Columns: `users.failed_login_attempts INTEGER`, `users.locked_until TIMESTAMPTZ`

### Token storage shape
- Access token: short-lived JWT signed with `JWT_SECRET`
- Refresh token: full JWT signed with `JWT_REFRESH_SECRET`, stored as `SHA-256(token)` in `users.refresh_token_hash`
- MFA intermediate: `{ userId, type: 'mfa_pending' }`, signed with `JWT_SECRET`, 5 min TTL â€” not stored in DB

### Patient/web access block
- `POST /api/auth/login` checks `Origin`/`Referer` header â€” patient role hitting web portals gets HTTP 403; mobile (no Origin) passes

### Ownership Boundaries
- **Owns** `backend/middleware/auth.js`, `backend/utils/jwt.js`, `backend/utils/mfa.js`, and all of `backend/tests/security/`.
- **Does NOT own** other middleware or utils in those directories â€” those belong to **backend-api** tentacle.
- Root `RBAC_MATRIX.md` is the comprehensive per-route access table (170 routes, security gaps). `RBAC_MATRIX.md` in this folder is the high-level module summary. Both are canonical for different purposes.

### Security regression specs (`backend/tests/security/`)
| File | Coverage |
|---|---|
| `jwt-tampering.spec.js` | Forged/modified JWT payloads rejected |
| `path-traversal.spec.js` | Directory traversal in file paths rejected |
| `rbac.spec.js` | Role boundaries enforced per endpoint |
| `upload-encryption.spec.js` | File upload goes through AES layer |
| `column-encryption.spec.js` | `_encrypted` columns roundtrip correctly |
| `mfa-bypass.spec.js` | TOTP replay and skip attempts blocked |
| `refresh-token-revocation.spec.js` | Revoked refresh tokens rejected |
| `account-lock.spec.js` | Lock triggers at attempt 5, clears on success |
| `cors-allowlist.spec.js` | Non-allowlisted origins rejected |

### RBAC matrix reference
See `RBAC_MATRIX.md` in this folder for the full per-role / per-endpoint access table.

## Key Decisions
- **TOTP replay guard is in-process only**: `_usedCodes` Map in `mfa.js` is not shared across Node.js workers or processes. Single-node deployment is assumed. Cluster deployment requires Redis-backed replay guard.
- **MFA secret encrypted at rest**: speakeasy secret stored as `AES-256-CBC(secret)` in `users.mfa_secret_encrypted`. Key is the same `AES_ENCRYPTION_KEY` as column encryption â€” rotating it requires re-encrypting all MFA secrets.
- **bcrypt cost 12**: `hashPassword` uses cost factor 12. Adjust in `jwt.js` if compliance mandates a higher factor; benchmark against login latency budget.
- **`JWT_SECRET` reused for MFA tokens**: `mfa_pending` tokens share `JWT_SECRET` with access tokens. Separating them would require a third secret; current approach is acceptable because the `type` field is verified before any route action.
- **Refresh stored as hash**: Raw refresh token never stored â€” replay requires knowing the original token. Revocation sets `refresh_token_hash = NULL`.

## Conventions
- Auth middleware always applied as `router.use(authenticate)` at router level. Public routes (login, register, check-email, forgot-password) declared above this middleware in `auth.routes.js`.
- `authorize(...)` always paired with `authenticate` â€” never used standalone.
- Security specs in `backend/tests/security/` run via `npm run test:security` (Jest + junit reporter). Separate from unit tests in `backend/__tests__/`.
- Never log token values, password hashes, or MFA secrets â€” even at debug level.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:security-review`
- `ecc:hipaa-compliance`
- `ecc:healthcare-phi-compliance`
- `ecc:backend-patterns`
- `ecc:error-handling`
- `ecc:security-scan`
<!-- octogent:suggested-skills:end -->
