# File Service

Python FastAPI sidecar (v2.0.0): AES-256-CBC encrypts files in memory, uploads to Cloudflare R2.

## Scope

### Source files
- `file-service/main.py` â€” single-file FastAPI app (all endpoints, crypto, storage backend)
- `file-service/requirements.txt` â€” fastapi 0.109.0, uvicorn 0.27.0, aioboto3 12.5.0, cryptography 42.0.0, pydantic 2.5.3, python-multipart 0.0.6, python-dotenv 1.0.0, prometheus-client 0.20.0, python-magic 0.4.27
- `file-service/Dockerfile` â€” `python:3.12-slim` + `libmagic1` apt dep; built by `docker-compose.yml` `file-service:` service
- `file-service/tests/test_roundtrip.py` â€” 14-test pytest suite (crypto unit + HTTP integration)
- `file-service/KEY_ROTATION.md` â€” step-by-step AES key rotation procedure

### Endpoints
| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/health` | Liveness probe; returns `{status, service, timestamp}` |
| `GET` | `/metrics` | Prometheus scrape endpoint |
| `POST` | `/upload` | JSON body `{file_name, file_data (base64), user_id}`; encrypts and uploads to R2 |
| `POST` | `/upload/stream` | Multipart form upload; same crypto as `/upload`, no base64 overhead |
| `POST` | `/download` | JSON body `{file_key, iv (base64)}`; verifies HMAC, decrypts, returns base64 plaintext |
| `DELETE` | `/delete/{file_key:path}` | Removes object from R2 |

### Network position
Internal-only: bound to `file-service:8000` inside compose network. Backend reaches it via `FILE_SERVICE_URL=http://file-service:8000`. No public ingress; never proxied by Caddy or nginx.

## Key Decisions
- **Backend selector** (`STORAGE_BACKEND` env): `r2` (default) or `local` (tests; writes to `LOCAL_STORE_DIR`, default `/tmp/medime-uploads`). `_LocalS3` / `_LocalS3CM` mirror the aioboto3 async client API so handlers stay storage-agnostic.
- **Encryption shape**: AES-256-CBC + PKCS7 padding (`cryptography.hazmat`). Fresh 16-byte IV per upload. IV + original filename stored in R2 object metadata so download decrypts without a sidecar table.
- **HMAC-SHA256 integrity**: `HMAC_KEY` (separate 32-byte hex env var; falls back to `AES_ENCRYPTION_KEY` if unset) signs ciphertext after encryption. MAC stored in R2 metadata as `hmac-sha256`. Download verifies before decryption; returns `422` on mismatch and increments `file_service_decrypt_failures_total`.
- **MIME sniffing**: `python-magic` / `libmagic1` validates actual bytes match claimed extension before encryption. Extension-only check is bypassable; byte-level check is defence in depth.
- **Shared-secret header**: `FILE_SERVICE_SECRET` env var. When set, all non-exempt requests must include `X-Internal-Secret: <value>` (constant-time compare). Exempt paths: `/health`, `/metrics`, `OPTIONS`. Leave empty to disable (local dev).
- **Allowed extensions** hardcoded: `.pdf .jpg .jpeg .png .gif .dcm .txt .csv`. Reject all else at handler â€” backend already filters.
- **Async S3**: uses `aioboto3` so uvicorn workers don't block on R2 I/O.
- **Internal-only CORS**: `CORSMiddleware` allow_origins from `CORS_ORIGINS` env (default `http://backend:3000`).
- **`AES_ENCRYPTION_KEY` shared** with backend `utils/crypto.js` â€” same 32-byte hex key. Rotating it requires re-encrypting all stored objects (see `KEY_ROTATION.md`).

## Environment Variables
| Variable | Default | Purpose |
|---|---|---|
| `STORAGE_BACKEND` | `r2` | `r2` or `local` |
| `LOCAL_STORE_DIR` | `/tmp/medime-uploads` | Local backend root (tests only) |
| `R2_BUCKET_NAME` | `medime-files` | Target R2 bucket |
| `R2_ACCOUNT_ID` | â€” | Cloudflare account ID for endpoint URL |
| `R2_ACCESS_KEY_ID` | â€” | R2 credentials |
| `R2_SECRET_ACCESS_KEY` | â€” | R2 credentials |
| `R2_PUBLIC_URL` | `""` | Public base URL prepended to `file_key` in upload response; omit for key-only |
| `AES_ENCRYPTION_KEY` | `"0"Ã—64` âš ï¸ | 64-char hex (32-byte) AES-256 master key â€” **must be set in production** |
| `HMAC_KEY` | falls back to `AES_ENCRYPTION_KEY` | 64-char hex (32-byte) HMAC-SHA256 key â€” set separately for key separation |
| `FILE_SERVICE_SECRET` | `""` | Shared-secret header value; empty = disabled |
| `CORS_ORIGINS` | `http://backend:3000` | Comma-separated allowed origins |

## Conventions
- R2 object keys: `{user_id}/{uuid4().hex}{ext}.enc` â€” never user-supplied. Original filename in metadata only.
- Upload response shape: `{file_url, file_key, encryption_key_id, iv, original_name, size_bytes}`. Backend treats `file_key` as canonical identifier.
- `encryption_key_id` is hardcoded `"master-v1"` â€” versioning is nominal only.
- Single bucket per env (`R2_BUCKET_NAME`); no multi-bucket fanout.
- Logs go to stdout; container log driver handles rest. No structured logger.
- Tests run with `STORAGE_BACKEND=local` to avoid R2 network calls. Run: `cd file-service && pytest tests/`.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:fastapi-patterns`
- `ecc:fastapi-review`
- `ecc:python-patterns`
- `ecc:python-testing`
- `ecc:security-review`
- `deploying-over-ssh`
<!-- octogent:suggested-skills:end -->
