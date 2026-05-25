# Database — Open Items

## Schema Maintenance
- [x] ER diagram (`docs/er-diagram.md` + `docs/er-diagram.dbml`) — synced with migrations 007-017; added waitlist, cookie_consents tables, idx_appointments_doctor_status
- [x] `admin_permissions` JSONB column has no DB-layer JSON schema constraint — added `CHECK (admin_permissions IS JSON OBJECT)` via migration `018_admin_permissions_check_constraint.sql`

## Data Growth
- [x] `medical_histories` is append-only — `018_medical_histories_retention.sql` created; 7-year HIPAA retention documented; archive procedure + idx_medical_histories_event_date added
- [x] `followup_reminders` cleanup — periodic archival worker added in `backend/workers/followup.js`; tests in `backend/__tests__/workers/followup.test.js`
- [x] `schema_migrations` table (migration 010) — verify migration runner checks this table to skip already-applied migrations; document the idempotency mechanism — verified in `deploy.sh` `run_migration()`; documented in `database/MIGRATIONS.md`; test at `tests/database/validate-migration-runner.sh`

## Index Review
- [x] Audit migration 014 performance indexes — audited in `database/INDEX_AUDIT_014.md`; `018_sort_covering_indexes.sql` adds covering indexes for 5 hot queries
- [x] `idx_appointments_no_double_book` — verified covers `SELECT FOR UPDATE` shape; EXPLAIN output in CONTEXT.md; known gap: 23505 race returns 500 not 409

## Operational
- [x] Never-drop policy — `docs/column-decommission-policy.md` created; pre-commit hook at `scripts/hooks/pre-commit` blocks DROP; installer at `scripts/setup-hooks.sh`
- [x] Next migration slot — 018_ is next available; documented in CONTEXT.md (3 worker branches each used 018_; renumber to 018/019/020 before deploying)

## Legal & Compliance
- [x] **`cookie_consents` table missing** — created `017_cookie_consents.sql` (016 taken by waitlist): `user_id UUID FK NULLABLE`, `session_id TEXT`, `categories_accepted TEXT[]`, `consented_at TIMESTAMPTZ`, `ip_address TEXT`, `user_agent TEXT`, `policy_version TEXT`, `withdrawn_at TIMESTAMPTZ`; indexes on user_id and consented_at
- [ ] **`audit_logs` retention enforcement** — `privacy.html` states 2-year retention; add a CHECK or trigger that prevents selects of `audit_logs` rows older than 730 days, or document the purge job that enforces it
- [ ] **GDPR erasure tracking** — `gdpr.routes.js` schedules 30-day wipe but no `gdpr_erasure_requests` table tracks pending/completed erasures; add `017_gdpr_erasure_requests.sql` with `user_id`, `requested_at`, `scheduled_wipe_at`, `wiped_at NULLABLE`
