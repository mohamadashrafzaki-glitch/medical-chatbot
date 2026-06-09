# MediMe — Manual Ops Runbook (post-audit, 2026-06-07)

These steps **cannot be automated safely** — they touch live credentials, irreversible key state, or production env vars. Do them on the server (`root@167.99.247.130`, key `~/.ssh/medime_deploy`). Order matters: **do §1–§3 BEFORE rebuilding the `file-service` container**, or it will crash-loop.

---

## ⚠️ Why these are manual

| Item | Risk if automated blindly |
|---|---|
| AES key rotation | Existing patient files become **permanently undecryptable** (encrypted with old key) |
| R2 key rotation | Requires Cloudflare dashboard — no CLI from this repo |
| Triage key rotation | In-stack now: set in `.env` (read by `backend`) + `triage-engine` service env, then `docker compose up -d backend triage-engine` |
| `HMAC_KEY` empty | `file-service/main.py:266` raises `RuntimeError` on boot → container crash-loop |
| Production secrets | Must never be committed; live `.env` lives only on the server |

---

## §1. Rotate exposed credentials (treat as COMPROMISED)

The old values were committed in `.env.example` (now scrubbed). Assume leaked — rotate all.

### 1a. Cloudflare R2 token
1. Cloudflare Dashboard → R2 → **Manage R2 API Tokens** → revoke the old token (`R2_ACCESS_KEY_ID=8d694b55…`).
2. Create a new token (Object Read & Write, bucket `medime`).
3. Copy new `R2_ACCESS_KEY_ID` + `R2_SECRET_ACCESS_KEY`.

### 1b. Triage shared key
```bash
openssl rand -hex 32   # new TRIAGE_SHARED_KEY
```
Update it in BOTH places: server `.env` (read by the `backend` service) and the `triage-engine` service env that checks `X-Triage-Key`. The engine now runs in-stack (`triage-engine` + `ollama` containers) at `http://triage-engine:8000` — no ngrok tunnel. Apply with `docker compose up -d backend triage-engine`.

### 1c. AES_ENCRYPTION_KEY — ⚠️ DO NOT SWAP IN PLACE
The file-service uses **key-id versioning + a key registry**. Rotating correctly = ADD a new key version, keep the old one for decrypting existing files. **Never delete/overwrite the old key** or old patient files are lost.

Procedure (key-versioned rotation):
```bash
openssl rand -hex 32   # new AES key, e.g. v2
```
1. Add the new key as a NEW version in the file-service key registry (keep old key as v1, decrypt-only).
2. New uploads encrypt with v2; downloads pick the key by stored key-id.
3. (Optional, later) run a background re-encrypt migration v1→v2, then retire v1.

> If you have NOT actually had a breach and the repo is private, you MAY keep the current live AES key (do NOT change it) and only scrub the example file — lowest risk. Rotate only if the key truly leaked publicly.

---

## §2. Set server `.env` secrets

SSH in and edit `/opt/medime/.env`:
```bash
ssh -i ~/.ssh/medime_deploy root@167.99.247.130
nano /opt/medime/.env
```

Set / confirm these keys (generate each with `openssl rand -hex 32`):

```ini
# Backend ↔ file-service shared auth (enables the new X-Internal-Secret guard, audit H2)
INTERNAL_SECRET=<openssl rand -hex 32>

# File-service HMAC integrity key — MUST differ from AES_ENCRYPTION_KEY (audit C2)
HMAC_KEY=<openssl rand -hex 32, DIFFERENT from AES key>

# From §1
TRIAGE_SHARED_KEY=<new from 1b>
R2_ACCESS_KEY_ID=<new from 1a>
R2_SECRET_ACCESS_KEY=<new from 1a>

# Leave AES_ENCRYPTION_KEY as-is unless truly rotating (see §1c)
```

**Critical:** `INTERNAL_SECRET` must be **identical** in the backend env and the file-service env (same container `.env` here, so one value covers both). `HMAC_KEY` must be set to a non-empty 64-hex string or file-service won't boot.

---

## §3. Apply migration 038 (email-OTP lockout — audit H6)

New column `pending_email_attempts`. Without it, the email-change verify route errors.
```bash
ssh -i ~/.ssh/medime_deploy root@167.99.247.130
cd /opt/medime
docker cp database/migrations/038_pending_email_attempts.sql \
  "$(docker compose ps -q db)":/tmp/038.sql
docker compose exec -T db psql -U medime_user -d medime_db -f /tmp/038.sql
```
(Idempotent — uses `ADD COLUMN IF NOT EXISTS`.)

---

## §4. Deploy & rebuild (only AFTER §1–§3)

```bash
ssh -i ~/.ssh/medime_deploy root@167.99.247.130 \
  'sed -i "s/\r//" /opt/medime/scripts/deploy.sh && cd /opt/medime && bash scripts/deploy.sh'
```
Rebuilds backend + file-service containers, restarts.

---

## §5. Verify

```bash
# Backend health
curl http://localhost:3000/api/health        # → {"status":"ok"}

# File-service booted (HMAC_KEY present, no crash-loop)
docker compose -f /opt/medime/docker-compose.yml ps file-service   # → Up
docker compose logs --tail=30 file-service                          # no RuntimeError

# INTERNAL_SECRET enforced — upload without header should now 401/403
# (backend sends it automatically; a raw curl without the header should be rejected)

# Migration applied
docker compose exec -T db psql -U medime_user -d medime_db \
  -c "\d users" | grep pending_email_attempts                       # → column exists
```

---

## §6. Checklist

- [ ] R2 token rotated (Cloudflare) + new keys in server `.env`
- [ ] `TRIAGE_SHARED_KEY` rotated both sides
- [ ] AES key decision made (kept, or key-versioned rotation — NOT in-place swap)
- [ ] `INTERNAL_SECRET` set (same value backend + file-service)
- [ ] `HMAC_KEY` set, non-empty, ≠ AES key
- [ ] Migration 038 applied
- [ ] `deploy.sh` run
- [ ] All §5 checks pass
