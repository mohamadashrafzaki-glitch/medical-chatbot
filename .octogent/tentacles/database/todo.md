# Todo

- [x] Add a `schema_migrations` tracking table + replace `|| true` deploy pattern with proper applied/skipped status logging
- [x] Generate ER diagram from `schema.sql` (dbdiagram.io DSL or schemaspy) and check into `docs/` so cross-cutting joins are visible
- [x] Audit FK ON DELETE behaviors — mix of `CASCADE` and `SET NULL`; document why each chose what (cascade clinical history vs retain audit trail)
- [x] Add indexes for hot paths from pg_stat_statements (likely `appointments(patient_id, status)`, `medical_histories(patient_id, event_date DESC)`)
- [x] Backfill missing migration files for `schema.sql` changes that happened pre-007 — no migration covers base schema if new env spins up after divergence
- [x] Add `database/rollback/` directory with reverse-script per migration for emergency rollback (additive-only policy means manual data scripts)
- [x] Document + script `AES_ENCRYPTION_KEY` rotation: re-encrypt every `_encrypted` column with new key while old key still resolves reads
- [x] Move `seed.sql` test accounts into `004_test_accounts.sql`-style flow gated by `NODE_ENV != 'production'`
