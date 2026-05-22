# Tooling — Open Items

- `agents/agent.ts` `add` tool is a placeholder (adds two numbers). Replace with a real MediMe-domain tool or remove before any production agent deployment.
- `app/` Next.js scaffold has no `package.json` visible at repo root for its own dependencies — confirm it is tracked under the pnpm workspace or document how to run it locally.
- `scripts/rotate_keys.py` uses `hmac.new(...)` which is not a valid Python call (`hmac.new` does not exist); should be `hmac.new` → `hmac.HMAC(...)` or the `hmac.new` alias. Verify against Python 3.12 and add to the pytest suite in `file-service/tests/`.
- `gen-worker-vars.js` hardcodes an absolute Windows path (`C:\Users\moham\...`) for `contextPath`. Parameterise via `process.env` or `path.resolve(__dirname, ...)` to make it portable across machines.
- No tests cover `rotate_keys.py` — add a unit test using a `STORAGE_BACKEND=local` mock or `moto` S3 stub.
