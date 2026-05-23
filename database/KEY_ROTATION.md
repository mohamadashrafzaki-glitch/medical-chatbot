# AES Encryption Key Rotation Runbook

## Overview

MediMe encrypts sensitive database columns using **AES-256-CBC** via `backend/utils/crypto.js`.
The encryption key is stored in the `AES_ENCRYPTION_KEY` environment variable (64 hex chars = 32 bytes).

Stored format per column: `<iv_hex>:<ciphertext_hex>`

---

## Encrypted Columns

| Table | Column | Sensitivity |
|---|---|---|
| `user_profiles` | `emergency_contact_encrypted` | PHI — patient emergency contact |
| `user_profiles` | `allergies_encrypted` | PHI — patient allergy list |
| `payment_methods` | `token_encrypted` | PCI — payment card token |
| `pharmacy_inventory` | `batch_number_encrypted` | Regulatory — drug batch traceability |
| `pharmacy_inventory` | `supplier_notes_encrypted` | Business — supplier info |

> Note: Files uploaded via the file-service (Cloudflare R2) use a separate per-file IV stored
> in object metadata and are encrypted with the same `AES_ENCRYPTION_KEY`. Rotating that key
> also requires re-downloading, re-encrypting, and re-uploading every file in R2.
> Use `file-service/scripts/rotate_keys.py` for R2 rotation — see `scripts/README.md`
> for the combined DB + R2 runbook.

---

## Prerequisites

- Node.js 18+ on the machine running the script
- `pg` npm package: `npm install pg` (already present in `backend/`)
- Network access to the production PostgreSQL instance
- Both the **old** and **new** keys available as hex strings

---

## Key Rotation Procedure

### Step 1 — Generate the new key

```bash
openssl rand -hex 32
# Example output: a3f1e9c2b7d4082e6a1f3c5d9e2b8470a1d3f5e7c9b2a4f6e8d0c2b4a6f8e0d2
```

Store the output — this is your `NEW_AES_KEY`.

### Step 2 — Dry-run (no DB writes)

Verify the script can connect and decrypt all rows using the old key:

```bash
OLD_AES_KEY=<current 64-hex key> \
NEW_AES_KEY=<new 64-hex key> \
DATABASE_URL=postgres://medime_user:<password>@<host>:5432/medime_db \
node scripts/rotate_aes_key.js --dry-run
```

Review log output. Any `WARN: decrypt failed` lines indicate rows that cannot be decrypted
with the old key — investigate before proceeding.

### Step 3 — Apply rotation (writes to DB)

```bash
OLD_AES_KEY=<current 64-hex key> \
NEW_AES_KEY=<new 64-hex key> \
DATABASE_URL=postgres://medime_user:<password>@<host>:5432/medime_db \
node scripts/rotate_aes_key.js
```

The script:
1. Reads every row in each encrypted table
2. Decrypts each field with the old key
3. Re-encrypts with the new key (fresh random IV per field)
4. Writes back inside a **per-table transaction** — if any row fails, the entire table rolls back

### Step 4 — Update `.env` and restart services

```bash
# On the production server (via SSH or CI/CD secret update):
# 1. Update GitHub Secret AES_ENCRYPTION_KEY to the new value
# 2. The backend-deploy workflow will re-deploy with the new key
```

Or for manual update:

```bash
# Edit /opt/medime/.env on the server
AES_ENCRYPTION_KEY=<new 64-hex key>

# Restart backend and file-service
docker compose restart backend file-service
```

**Important:** Update the key in `.env` AFTER the DB rotation is complete. The old key must
remain active for reads until all DB rows are re-encrypted.

### Step 5 — Verify

```bash
# Confirm backend starts cleanly and can decrypt
docker compose logs backend | grep -i "aes\|encrypt\|error"

# Run a quick API health check
curl https://api.medime.dev/api/health
```

---

## Rollback Procedure

If the rotation fails mid-way:

1. The script rolls back the failed table's transaction automatically.
2. Tables processed successfully before the failure already hold new-key ciphertext.
3. Tables not yet processed still hold old-key ciphertext.

**Rollback options:**

**Option A — Re-run with keys swapped** (if new key was partially applied):

```bash
OLD_AES_KEY=<new key>  NEW_AES_KEY=<old key>  \
DATABASE_URL=...  node scripts/rotate_aes_key.js
```

This re-encrypts already-rotated tables back to the old key. Tables never rotated are
unaffected (old key decrypts → old key re-encrypts → same ciphertext shape).

**Option B — Restore from backup** (cleanest):

```bash
# Identify the most recent backup before rotation
# Restore just the affected tables from the backup
pg_restore --table=user_profiles --table=payment_methods \
           --table=pharmacy_inventory -d medime_db backup.dump
```

Ensure the backup pre-dates the rotation run. The `backup` directory (DB backup service) runs
nightly at 02:00 UTC.

---

## Production Notes

- Run during off-peak hours (e.g., 03:00–05:00 UTC).
- Do NOT change `AES_ENCRYPTION_KEY` in the running service until the DB rotation finishes.
- The file-service reads `AES_ENCRYPTION_KEY` at startup; restart it after the env update.
- Audit log: the rotation script itself does not write to `audit_logs`. Consider adding a
  manual entry after a successful rotation: `action='aes_key_rotation'`, `resource_type='system'`.
- After rotation, revoke the old key from all secret stores (GitHub Secrets, any vaults).
