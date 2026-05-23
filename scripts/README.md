# scripts/

Operational scripts for MediMe. Two distinct rotation tools exist — one per data store.

## Tool inventory

### `rotate_aes_key.js` — PostgreSQL column rotation (canonical for backend)

Re-encrypts every `_encrypted` column in the database under a new AES-256-CBC key.

```
OLD_AES_KEY=<64-hex-old>  NEW_AES_KEY=<64-hex-new>  \
DATABASE_URL=postgres://...  node scripts/rotate_aes_key.js [--dry-run]
```

Scope: `user_profiles`, `payment_methods`, `pharmacy_inventory` tables.
Runbook: `database/KEY_ROTATION.md`

### `file-service/scripts/rotate_keys.py` — Cloudflare R2 file rotation (canonical for file service)

Re-encrypts every encrypted object in R2 storage under a new AES-256-CBC + HMAC key pair.

```
STORAGE_BACKEND=r2 \
OLD_AES_ENCRYPTION_KEY=<64-hex>  NEW_AES_ENCRYPTION_KEY=<64-hex> \
R2_ACCOUNT_ID=<id>  R2_ACCESS_KEY_ID=<id>  R2_SECRET_ACCESS_KEY=<secret> \
R2_BUCKET_NAME=<bucket> \
python file-service/scripts/rotate_keys.py <manifest-file>
```

For local testing: `STORAGE_BACKEND=local LOCAL_STORE_DIR=/tmp/medime-uploads`
Tests: `cd file-service && pytest tests/test_rotate_keys.py`

## Full key rotation procedure

Both tools must run together during a key rotation — they operate on separate data stores
that share the same `AES_ENCRYPTION_KEY` value:

1. Run `rotate_aes_key.js --dry-run` → verify DB decrypt succeeds
2. Run `rotate_aes_key.js` → re-encrypt DB columns
3. Build R2 manifest (list of object keys to rotate)
4. Run `file-service/scripts/rotate_keys.py <manifest>` → re-encrypt R2 files
5. Update `AES_ENCRYPTION_KEY` in `.env` and restart `backend` + `file-service`

See `database/KEY_ROTATION.md` for the full runbook.

## archive/

Contains deprecated scripts. Do not use for production operations.

| File | Replaced by |
|---|---|
| `archive/rotate_keys.py` | `file-service/scripts/rotate_keys.py` |
| `archive/test_rotate_keys.py` | `file-service/tests/test_rotate_keys.py` |

The archived `rotate_keys.py` used non-standard env vars (`OLD_AES`/`NEW_AES`/`NEW_HMAC`)
and lacked local-backend support. The canonical version corrects both.
