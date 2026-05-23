# Tooling — Open Items

- `scripts/rotate_keys.py` `hmac.new(...)` call is invalid Python 3.12 — fix to `hmac.HMAC(key, msg, digestmod)`. Add unit test using `moto` S3 stub in `file-service/tests/` once fixed.
- No tests cover `scripts/rotate_aes_key.js` — add Jest unit test; clarify whether this is the active path or superseded by `rotate_keys.py`.
- `gen-worker-vars.js` hardcodes an absolute Windows path (`C:\Users\moham\...`) for `contextPath`. Parameterise via `process.env` or `path.resolve(__dirname, ...)` to make it portable across machines.
- No tests cover `rotate_keys.py` — add a unit test using a `STORAGE_BACKEND=local` mock or `moto` S3 stub.
