# Database

PostgreSQL 16 schema, 35+ tables, 13 enum types, numbered idempotent migrations.

## Scope
- `database/schema.sql` — full DDL: extensions (uuid-ossp, pgcrypto), 13 enum types (`user_role`, `appointment_status`, `order_status`, `notification_type`, `subscription_tier`, `schedule_item_type`, `invitation_status`, `chat_role`, `verification_status`, …), 35+ tables with `_encrypted` columns for PII
- `database/seed.sql` — initial seed data
- `database/migrations/` — numbered, idempotent: 002_mfa, 003_admin_setup, 004_test_accounts, 005_roles, 006_pending_email, 007_clinical_workflow, 008_ensure_clinical_tables, 009_admin_permissions, 010_schema_migrations_table, 010_hot_path_indexes, 010_backfill_entity_staff, 011_hot_path_indexes, 011_backfill_password_reset_tokens, 012_backfill_entity_staff, 012_backfill_performance_indexes, 013_backfill_password_reset_tokens, 014_backfill_performance_indexes

> ⚠️ **Duplicate migration numbers**: 010, 011, and 012 each have two files with different names. This violates the monotonic convention and causes unpredictable `psql` execution order in CI. Next migration must audit and renumber these to be strictly sequential before adding 015.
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

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:database-migrations`
- `ecc:postgres-patterns`
<!-- octogent:suggested-skills:end -->
