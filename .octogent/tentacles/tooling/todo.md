# Tooling — Open Items

- [x] No tests cover `scripts/rotate_aes_key.js` — add Jest unit test verifying re-encryption roundtrip (use `STORAGE_BACKEND=local` or `moto` S3 stub)
- [x] `gen-worker-vars.js` hardcodes an absolute Windows path (`C:\Users\moham\...`) for `contextPath` — parameterise via `process.env` or `path.resolve(__dirname, ...)` for portability
