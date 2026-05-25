# Column / Table Decommission Policy

MediMe migrations are **additive only**. `DROP COLUMN` and `DROP TABLE` are
forbidden in migration files unless all steps of this handover process are
complete and signed off.

## Why

`DROP` is irreversible on the primary and all replicas the moment the
transaction commits. Patient data (PII, clinical records) cannot be recovered
from backups without a full restore — a high-risk, multi-hour operation. The
`_encrypted` column convention means equality queries on dropped columns silently
return no rows instead of failing loudly, making data-loss bugs hard to detect.

---

## Handover Checklist

Work through every step in order. Each step must be completed and verified
before moving to the next.

### Step 0 — Identify the column / table

- [ ] Record the exact column or table name, owning migration file, and
      first-commit SHA that introduced it.
- [ ] Confirm no `_encrypted` data exists in the column that has not been
      migrated to its replacement column.

### Step 1 — Application-layer removal (2–4 weeks before DB drop)

- [ ] Remove all SELECT / INSERT / UPDATE references from backend routes and
      models. Search: `grep -r "column_name" backend/`.
- [ ] Deploy the code change and verify zero `SELECT column_name` queries
      appear in `pg_stat_activity` or slow-query logs for 72 hours.
- [ ] For columns with `_encrypted` suffix: confirm the replacement column
      is written and readable by all active app versions (including any
      in-flight mobile APKs that may query old schema).

### Step 2 — Deprecation migration (1–2 weeks before DB drop)

Create a migration that renames the column to `<name>_deprecated_YYYYMMDD`:

```sql
-- Migration NNN: deprecate column <name> (pre-drop soft rename)
-- Safe to re-run (uses IF EXISTS guard)
DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = '<table>' AND column_name = '<name>'
  ) THEN
    ALTER TABLE <table> RENAME COLUMN <name> TO <name>_deprecated_20260101;
  END IF;
END $$;
```

This causes any surviving app query to fail immediately (rather than silently
return `NULL`), giving one final opportunity to catch missed references.

- [ ] Deploy and monitor error logs for 24–48 hours.
- [ ] Confirm zero errors from the renamed column.

### Step 3 — Drop migration (after Step 2 is stable)

Only create this migration after Step 2 has been stable for the agreed soak
window (minimum 48 hours; 2 weeks for PII columns).

```sql
-- Migration NNN: drop deprecated column <name>_deprecated_YYYYMMDD
-- Safe to re-run (uses IF EXISTS guard)
DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = '<table>' AND column_name = '<name>_deprecated_20260101'
  ) THEN
    ALTER TABLE <table> DROP COLUMN <name>_deprecated_20260101;
  END IF;
END $$;
```

- [ ] Verify migration in staging against a production data snapshot before
      applying to production.
- [ ] Take a point-in-time backup of the production database **immediately
      before** running the migration.
- [ ] Run the migration.
- [ ] Retain the backup for at least 30 days post-drop.

### Step 4 — Post-drop cleanup

- [ ] Remove the deprecation + drop migrations from the `run_migration` blocks
      in `.github/workflows/backend-deploy.yml` (they are now no-ops).
- [ ] Update `database/schema.sql` to remove the column definition.
- [ ] Update `docs/er-diagram.md` and `docs/er-diagram.dbml`.
- [ ] Mark the CONTEXT.md Key Decisions entry if it referenced this column.

---

## Soak window reference

| Column type | Minimum soak (Steps 2→3) |
|---|---|
| Non-PII, internal tracking | 48 hours |
| PII / `_encrypted` columns | 2 weeks |
| Any column in `medical_histories`, `referrals`, `appointments` | 4 weeks |

---

## Emergency bypass

If a `DROP` is genuinely required before the full soak window (e.g. production
incident), the following approvals are required before running:

1. CTO or lead engineer sign-off in writing (Slack DM + ticket comment).
2. Point-in-time backup confirmed.
3. Rollback plan documented (restore procedure, estimated RTO).

To bypass the pre-commit hook for a legitimate emergency drop, use
`git commit --no-verify` and immediately create a post-commit issue documenting
the bypass and linking the approval trail.

---

## Pre-commit enforcement

A pre-commit hook (`scripts/hooks/pre-commit`) checks every staged file under
`database/migrations/` for `DROP COLUMN` or `DROP TABLE` patterns and blocks
the commit with an instructional error message.

To install: `bash scripts/setup-hooks.sh`
