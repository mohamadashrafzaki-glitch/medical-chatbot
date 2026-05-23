# File Service — Open Items

## Security
- [x] `HMAC_KEY` falls back to `AES_ENCRYPTION_KEY` when unset — this violates key separation; document the risk and strongly recommend separate keys in `.env.example`; add startup warning log when both are the same
- [x] `encryption_key_id` is hardcoded `"master-v1"` — implement real key versioning so rotation can track which key encrypted which object; needed before first key rotation in production
- [x] Upload endpoint has no rate limiting — large or rapid uploads could DoS the service; add per-`user_id` rate limiting via middleware or nginx upstream

## Code Quality
- [x] Replace bare `print()` calls with Python structured logging (`logging` module or `structlog`) — container log driver captures stdout, but log levels and JSON format make filtering easier
- [x] `main.py` is a single 500+ line file — extract crypto, storage backend, and HMAC logic into separate modules for testability

## Testing
- [x] `scripts/rotate_keys.py` has no test coverage — add pytest unit test using `moto` S3 stub (or `STORAGE_BACKEND=local`) to verify re-encryption roundtrip (cross-ref tooling tentacle)
- [x] Add pytest test for MIME sniffing rejection — upload a file with `.pdf` extension but image/jpeg bytes; should return 400
- [x] Add pytest test for `FILE_SERVICE_SECRET` enforcement — request without header when secret is set should return 401
- [x] Add load test for `/upload/stream` endpoint — verify memory usage stays bounded under concurrent multipart uploads

## Operational
- [ ] Clarify relationship between `scripts/rotate_keys.py` and `scripts/rotate_aes_key.js` — which is the canonical rotation tool? Document and remove or archive the other
- [ ] `.dcm` (DICOM) in allowed extensions — document clinical justification; verify `python-magic` identifies DICOM bytes correctly before accepting
