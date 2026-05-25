# Database — Open Items

## Schema Maintenance
- [ ] ER diagram (`docs/er-diagram.md` + `docs/er-diagram.dbml`) — migrations 007 through 015 added `medical_histories`, `followup_reminders`, `referrals` columns, `admin_permissions` JSONB, `schema_migrations` table, CRM tables — sync ER diagram with current schema
- [ ] `admin_permissions` JSONB column has no DB-layer JSON schema constraint — add `CHECK (admin_permissions IS JSON OBJECT)` or a PostgreSQL domain to prevent malformed writes

## Data Growth
- [ ] `medical_histories` is append-only (immutable event log) with no partition or archival policy — add `RANGE PARTITION BY YEAR` or document a retention policy before production patient volume accumulates
- [ ] `followup_reminders` accumulates fired rows indefinitely — add a periodic cleanup job or a `deleted_at` archival pattern for `fired = true` rows older than 90 days
- [x] `schema_migrations` table (migration 010) — verify migration runner checks this table to skip already-applied migrations; document the idempotency mechanism — verified in `deploy.sh` `run_migration()`; documented in `database/MIGRATIONS.md`; test at `tests/database/validate-migration-runner.sh`

## Index Review
- [ ] Audit migration 014 performance indexes against actual query patterns — indexes are correct only if they match the WHERE/ORDER BY clauses in active queries; run `EXPLAIN ANALYZE` on the 5 hottest queries to confirm
- [ ] `idx_appointments_no_double_book` partial unique index — verify it covers the `SELECT ... FOR UPDATE` query shape in `appointments.routes.js`; add `EXPLAIN` output to CONTEXT

## Operational
- [ ] Never-drop policy — document explicit ops handover process for decommissioning columns (currently only stated as convention, not enforced); consider a pre-commit hook that alerts on `DROP COLUMN` / `DROP TABLE` in migration files
- [ ] Next migration should be `016_` — document what's queued or mark as available for next feature

## Legal & Compliance
- [x] **`cookie_consents` table missing** — created `017_cookie_consents.sql` (016 taken by waitlist): `user_id UUID FK NULLABLE`, `session_id TEXT`, `categories_accepted TEXT[]`, `consented_at TIMESTAMPTZ`, `ip_address TEXT`, `user_agent TEXT`, `policy_version TEXT`, `withdrawn_at TIMESTAMPTZ`; indexes on user_id and consented_at
- [ ] **`audit_logs` retention enforcement** — `privacy.html` states 2-year retention; add a CHECK or trigger that prevents selects of `audit_logs` rows older than 730 days, or document the purge job that enforces it
- [ ] **GDPR erasure tracking** — `gdpr.routes.js` schedules 30-day wipe but no `gdpr_erasure_requests` table tracks pending/completed erasures; add `017_gdpr_erasure_requests.sql` with `user_id`, `requested_at`, `scheduled_wipe_at`, `wiped_at NULLABLE`
