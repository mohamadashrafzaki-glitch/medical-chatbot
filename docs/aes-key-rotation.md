# AES Encryption Key Rotation Runbook

MediMe encrypts sensitive columns (PII, payment tokens, pharmacy batch data) with AES-256-CBC.  
The key is `AES_ENCRYPTION_KEY` (64 hex chars = 32 bytes).  
This document describes how to rotate the key with zero downtime.

## Affected columns

| Table | Column |
|---|---|
| `user_profiles` | `emergency_contact_encrypted` |
| `user_profiles` | `allergies_encrypted` |
| `payment_methods` | `token_encrypted` |
| `pharmacy_inventory` | `batch_number_encrypted` |
| `pharmacy_inventory` | `supplier_notes_encrypted` |

If you add a new `_encrypted` column, append it to `TARGETS` in `backend/scripts/rotate-aes-key.js` before running a future rotation.

---

## How it works

`backend/utils/crypto.js` supports a fallback key via `AES_ENCRYPTION_KEY_OLD`.  
During the rotation window the app can decrypt rows encrypted with **either** key:

```
decrypt(ciphertext):
  1. try AES_ENCRYPTION_KEY  (new key)
  2. if null and AES_ENCRYPTION_KEY_OLD is set → try AES_ENCRYPTION_KEY_OLD
```

This means you can deploy the new key to the app **before** the rotation script finishes, without any read failures.

---

## Step-by-step procedure

### 1. Generate new key

```bash
openssl rand -hex 32
# e.g. → a3f1c9e7...  (64 chars)
```

### 2. Set fallback key in .env / GitHub Secrets

Add to your environment (alongside the existing `AES_ENCRYPTION_KEY`):

```
AES_ENCRYPTION_KEY_OLD=<current value of AES_ENCRYPTION_KEY>
AES_ENCRYPTION_KEY=<new key generated in step 1>
```

### 3. Deploy the updated app

Redeploy the backend so all running instances use the new primary key and can fall back to the old key.  
At this point reads still work for all rows (old key via fallback), new writes use the new key.

### 4. Dry-run the rotation script

From the production server (or a machine with DB access):

```bash
OLD_AES_KEY=<old key>  \
NEW_AES_KEY=<new key>  \
DATABASE_URL=<prod db url>  \
  node backend/scripts/rotate-aes-key.js --dry-run
```

Verify the output shows the expected row counts without errors.

### 5. Run the rotation script

```bash
OLD_AES_KEY=<old key>  \
NEW_AES_KEY=<new key>  \
DATABASE_URL=<prod db url>  \
  node backend/scripts/rotate-aes-key.js
```

Expected output per column:

```
Rotating user_profiles.emergency_contact_encrypted ...
  rotated=412  skipped(already new)=0  errors=0
...
Rotation complete.
```

The script is **idempotent**: rows already encrypted with the new key are skipped.  
Re-run if interrupted — it will pick up where it left off.

### 6. Remove the old key

Once the script completes with `errors=0` for all columns, remove `AES_ENCRYPTION_KEY_OLD` from all environments and redeploy.

```
# .env — remove this line:
AES_ENCRYPTION_KEY_OLD=<old key>
```

---

## Rollback

If something goes wrong **before** step 6:

- The old key is still in `AES_ENCRYPTION_KEY_OLD` — reads work.
- Any rows already rotated are readable via the new `AES_ENCRYPTION_KEY`.
- To rollback fully: swap the keys back (`AES_ENCRYPTION_KEY` ← old, remove `AES_ENCRYPTION_KEY_OLD`), then re-run the script with `OLD_AES_KEY=<new> NEW_AES_KEY=<old>` to reverse the re-encryption.

---

## Validation after rotation

```sql
-- Spot-check row counts (all should be > 0 if data exists)
SELECT COUNT(*) FROM user_profiles WHERE emergency_contact_encrypted IS NOT NULL;
SELECT COUNT(*) FROM payment_methods WHERE token_encrypted IS NOT NULL;
SELECT COUNT(*) FROM pharmacy_inventory WHERE batch_number_encrypted IS NOT NULL;
```

Then verify app reads work end-to-end via the Playwright suite:

```bash
cd tests/playwright && npx playwright test --reporter=line
```

---

## Adding new _encrypted columns

1. Add the column to `schema.sql` with the `_encrypted` suffix.
2. Add a migration (`NNN_name.sql`) — columns start NULL, app layer encrypts on write.
3. Append to `TARGETS` in `backend/scripts/rotate-aes-key.js`:
   ```js
   { table: 'new_table', columns: ['new_column_encrypted'] },
   ```
4. Document the column in the **Affected columns** table above.
