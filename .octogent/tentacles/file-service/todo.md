# Todo

- [x] Create `scripts/rotate_keys.py` — `KEY_ROTATION.md` step 3 references it but the file does not exist in the repo; currently only a skeleton code block in the doc
- [x] Add `HEALTHCHECK` instruction to `file-service/Dockerfile` — no container health probe; only `EXPOSE 8000` is set
- [x] Add startup assertion when `AES_ENCRYPTION_KEY` is unset or equals the zero-key fallback (`"0" * 64`) — silent fallback encrypts data with a known-bad key
- [x] Auto-fetch IV from R2 metadata on `POST /download` instead of requiring caller to pass it — IV is already stored in `Metadata["iv"]`; requiring clients to carry it creates wrong-IV risk
- [x] Add per-IP rate limiting on `POST /upload` and `POST /upload/stream` — large `.dcm` uploads are a DoS vector; no request-rate or byte-rate limit exists
