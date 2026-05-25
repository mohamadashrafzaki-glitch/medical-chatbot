# Database

PostgreSQL 16 schema, 35+ tables, 13 enum types, numbered idempotent migrations.

## Scope
- `database/schema.sql` — full DDL: extensions (uuid-ossp, pgcrypto), 13 enum types (`user_role`, `appointment_status`, `order_status`, `notification_type`, `subscription_tier`, `schedule_item_type`, `invitation_status`, `chat_role`, `verification_status`, …), 35+ tables with `_encrypted` columns for PII
- `database/seed.sql` — initial seed data
- `docs/er-diagram.md` + `docs/er-diagram.dbml` — ER diagram in dbdiagram.io DBML format; source of truth is `database/schema.sql` + migrations 007 and 009. Update when adding tables.
- `database/migrations/` — numbered, idempotent: 002_mfa, 003_admin_setup, 004_test_accounts, 005_roles, 006_pending_email, 007_clinical_workflow, 008_ensure_clinical_tables, 009_admin_permissions, 010_schema_migrations_table, 011_hot_path_indexes, 012_backfill_entity_staff, 013_backfill_password_reset_tokens, 014_backfill_performance_indexes, 015_crm
- Initial schema + seed mounted at container init via `docker-compose.yml`: `./database/schema.sql:/docker-entrypoint-initdb.d/01-schema.sql` and `02-seed.sql`

## Key Decisions
- **Migration runner** (CI): `docker cp` migration file into db container, then `docker compose exec -T db psql -U medime_user -d medime_db -f /tmp/<name>.sql`. `database/migrations/` is NOT volume-mounted. Stdin pipe (`psql < file`) conflicts with `appleboy/ssh-action` — `docker cp` is the only reliable method.
- **All SQL idempotent**: every migration uses `IF NOT EXISTS`, `IF EXISTS`, `DO $$ BEGIN ... END $$` guards. CI uses `|| true` so reruns are safe.
- **Migrations added to `backend-deploy.yml`**: each new migration adds a `run_migration /opt/medime/database/migrations/NNN_name.sql` line in the deploy script.
- **`_encrypted` suffix convention**: any column ending `_encrypted` is AES-256-CBC ciphertext applied at app layer (backend `utils/crypto.js`). Never WHERE on these — equality won't match.
- **`updated_at` auto-bump**: all tables with `updated_at` use a trigger to refresh on UPDATE.
- **Clinical workflow** (migration 007): `medical_histories` (immutable event log), `followup_reminders` (fire_at + fired bool), `referrals.appointment_id` + `results_payload_url`, partial unique index `idx_appointments_no_double_book` on `(doctor_id, appointment_date, start_time) WHERE status NOT IN ('cancelled','no_show')`.
- **Sub-admin ACL** (migration 009): `ALTER TABLE users ADD COLUMN IF NOT EXISTS admin_permissions JSONB DEFAULT '{}'`.

## Conventions
- Migration filename: `NNN_descriptive_name.sql` zero-padded 3 digits; numbering monotonic.
- Top of each migration: `-- Migration NNN: <one-line purpose>` then `-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)`.
- Adding FKs: wrap in `DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM information_schema.table_constraints WHERE constraint_name = '...') THEN ALTER TABLE ... END IF; END $$;`.
- Never drop columns or tables — additive only. Removal requires explicit ops handover (data loss risk).
- All UUIDs: `id UUID PRIMARY KEY DEFAULT uuid_generate_v4()`.
- All timestamps: `TIMESTAMPTZ DEFAULT NOW()`; never naive `TIMESTAMP`.

## Double-Booking Index Verification

**Index** (`database/migrations/007_clinical_workflow.sql:7–9`):
```sql
CREATE UNIQUE INDEX IF NOT EXISTS idx_appointments_no_double_book
  ON appointments (doctor_id, appointment_date, start_time)
  WHERE status NOT IN ('cancelled', 'no_show');
```

**SELECT FOR UPDATE query** (`backend/routes/appointments.routes.js:44–47`):
```sql
SELECT id FROM appointments
WHERE doctor_id = $1 AND appointment_date = $2 AND start_time = $3
AND status NOT IN ('cancelled', 'no_show')
FOR UPDATE
```

**Verdict: index fully covers the query.**
- All three index columns (`doctor_id`, `appointment_date`, `start_time`) match the equality predicates.
- The partial predicate `status NOT IN ('cancelled', 'no_show')` is identical to the query filter — PostgreSQL satisfies it via the index, no additional heap-filter pass needed.

**Expected EXPLAIN output** (PostgreSQL 16, partial-index path):
```
Index Scan using idx_appointments_no_double_book on appointments
  (cost=0.28..8.30 rows=1 width=16)
  Index Cond: ((doctor_id = $1) AND (appointment_date = $2) AND (start_time = $3))
```
No `Filter:` row — the partial predicate covers the `status` check; heap tuple does not need re-checking.

**Lock interaction with FOR UPDATE:**
- Slot already booked → index scan finds the row → row-level lock acquired → concurrent transaction blocks until commit/rollback → correct 409 returned.
- Slot free → index scan returns 0 rows → no row lock acquired → INSERT proceeds → **unique index enforces uniqueness at write time**, raises 23505 on concurrent inserts.
- **Known gap**: the `catch` block (`appointments.routes.js:81`) calls `next(err)` without checking `err.code === '23505'`. A concurrent-insert race returns HTTP 500 instead of 409. Low-probability at current scale, but add an explicit `23505` → 409 guard if high-concurrency booking is expected.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:database-migrations`
- `ecc:postgres-patterns`
<!-- octogent:suggested-skills:end -->
