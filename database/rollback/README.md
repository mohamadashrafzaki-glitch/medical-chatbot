# Database Rollback Scripts

Emergency reverse-scripts for each migration. Read this entire file before running anything.

## Policy

MediMe migrations are **additive-only** — columns and tables are never dropped in forward migrations. These rollback scripts are therefore **destructive by definition** and must be treated as emergency procedures.

**Rules before executing any rollback:**

1. Take a full `pg_dump` backup immediately before running.
2. Run in a transaction (`BEGIN; ... COMMIT;`). Test on staging first.
3. Notify the on-call engineer — rollbacks affect live patient data.
4. After rollback, redeploy the matching backend tag so app code and schema stay in sync.
5. HIPAA note: any script that DROPs a table containing patient records (`medical_histories`, `followup_reminders`) causes **permanent data loss** unless the backup is restored. Confirm with the data-protection officer before proceeding.

## How to run

```bash
# 1. Backup
docker compose exec db pg_dump -U medime_user medime_db > /tmp/pre_rollback_$(date +%Y%m%d_%H%M%S).sql

# 2. Copy script into container
docker cp database/rollback/rollback_NNN_name.sql $(docker compose ps -q db):/tmp/

# 3. Run inside a transaction
docker compose exec -T db psql -U medime_user -d medime_db \
  -c "BEGIN;" \
  -f /tmp/rollback_NNN_name.sql \
  -c "COMMIT;"
```

If any step errors, the transaction rolls back automatically. Confirm output before committing.

## Migration map

| Migration | Forward change | Rollback risk |
|-----------|---------------|---------------|
| 002_mfa | Added MFA + email-verification columns to `users` | LOW — drops columns; pre-migration `is_email_verified` state is unrecoverable |
| 003_admin_setup | Inserted super-admin row | MEDIUM — deletes super-admin; re-run migration to restore |
| 004_test_accounts | Inserted all test accounts | LOW — only test data |
| 005_roles | Added `roles[]` column + populated it | LOW — drops column; any app code reading `roles` breaks immediately |
| 006_pending_email | Added pending-email-change columns | LOW — drops columns |
| 007_clinical_workflow | Added referral columns, created `medical_histories` + `followup_reminders` tables, double-booking index | **HIGH — table drops lose all patient history** |
| 008_ensure_clinical_tables | Safety-net repeat of 007 | **HIGH — same as 007** |
| 009_admin_permissions | Added `admin_permissions` JSONB column | LOW — drops column; sub-admin ACL data lost |
| 010_schema_migrations_table | Created `schema_migrations` tracking table | LOW — drops metadata table; runner falls back to re-executing all migrations on next deploy (SQL IF NOT EXISTS guards keep that safe) |
