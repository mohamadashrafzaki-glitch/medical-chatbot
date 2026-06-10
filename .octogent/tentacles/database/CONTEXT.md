# Database

PostgreSQL 16 schema, 35+ tables, 13 enum types, numbered idempotent migrations.

## Scope
- `database/schema.sql` â€” full DDL: extensions (uuid-ossp, pgcrypto), 13 enum types (`user_role`, `appointment_status`, `order_status`, `notification_type`, `subscription_tier`, `schedule_item_type`, `invitation_status`, `chat_role`, `verification_status`, â€¦), 35+ tables with `_encrypted` columns for PII
- `database/seed.sql` â€” initial seed data
- `docs/er-diagram.md` + `docs/er-diagram.dbml` â€” ER diagram in dbdiagram.io DBML format; source of truth is `database/schema.sql` + migrations 007 and 009. Update when adding tables.
- `database/migrations/` â€” numbered, idempotent through 025. Canonical deployed set: 002_mfa â€¦ 009, 010_schema_migrations_table, 011 â€¦ 017_cookie_consents, 018_admin_permissions_check_constraint, 019_gdpr_erasure_requests, 020_audit_logs_retention, 021 (reserved), 022_medical_histories_retention, 023_sort_covering_indexes, 024_gdpr_erasure_scheduled_wipe, 025_patient_registration. **Next available slot: 026\_**
- Initial schema + seed mounted at container init via `docker-compose.yml`: `./database/schema.sql:/docker-entrypoint-initdb.d/01-schema.sql` and `02-seed.sql`

## Key Decisions
- **Migration runner** (CI): `docker cp` migration file into db container, then `docker compose exec -T db psql -U medime_user -d medime_db -f /tmp/<name>.sql`. `database/migrations/` is NOT volume-mounted. Stdin pipe (`psql < file`) conflicts with `appleboy/ssh-action` â€” `docker cp` is the only reliable method.
- **All SQL idempotent**: every migration uses `IF NOT EXISTS`, `IF EXISTS`, `DO $$ BEGIN ... END $$` guards. CI uses `|| true` so reruns are safe.
- **Migrations added to `backend-deploy.yml`**: each new migration adds a `run_migration /opt/medime/database/migrations/NNN_name.sql` line in the deploy script.
- **`_encrypted` suffix convention**: any column ending `_encrypted` is AES-256-CBC ciphertext applied at app layer (backend `utils/crypto.js`). Never WHERE on these â€” equality won't match.
- **`updated_at` auto-bump**: all tables with `updated_at` use a trigger to refresh on UPDATE.
- **Clinical workflow** (migration 007): `medical_histories` (immutable event log), `followup_reminders` (fire_at + fired bool), `referrals.appointment_id` + `results_payload_url`, partial unique index `idx_appointments_no_double_book` on `(doctor_id, appointment_date, start_time) WHERE status NOT IN ('cancelled','no_show')`. Index fully covers the `SELECT ... FOR UPDATE` in `appointments.routes.js`: slot taken â†’ row lock â†’ block â†’ 409; slot free â†’ INSERT â†’ `23505` error code â†’ 409.
- **Sub-admin ACL** (migration 009): `ALTER TABLE users ADD COLUMN IF NOT EXISTS admin_permissions JSONB DEFAULT '{}'`.

## Conventions
- Migration filename: `NNN_descriptive_name.sql` zero-padded 3 digits; numbering monotonic.
- Top of each migration: `-- Migration NNN: <one-line purpose>` then `-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)`.
- Adding FKs: wrap in `DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM information_schema.table_constraints WHERE constraint_name = '...') THEN ALTER TABLE ... END IF; END $$;`.
- Never drop columns or tables â€” additive only. Removal requires explicit ops handover (data loss risk).
- All UUIDs: `id UUID PRIMARY KEY DEFAULT uuid_generate_v4()`.
- All timestamps: `TIMESTAMPTZ DEFAULT NOW()`; never naive `TIMESTAMP`.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:database-migrations`
- `ecc:postgres-patterns`
- `ecc:security-review`
- `applying-sql-migrations`
- `deploying-over-ssh`
<!-- octogent:suggested-skills:end -->
