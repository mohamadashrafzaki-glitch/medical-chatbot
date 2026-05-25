-- Migration 019: audit_logs 2-year retention policy and purge infrastructure
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)
--
-- WHY: privacy.html §Data Retention states "Audit logs: 2 years rolling".
-- Without an enforcement mechanism the table grows unbounded.  This migration:
--   1. Documents the 730-day retention policy on the live table via COMMENT.
--   2. Creates a cold-store archive table (no FKs — referenced users may be
--      deleted before archival runs; self-contained records for legal review).
--   3. Adds a created_at index to support efficient range scans during purge.
--   4. Provides an idempotent purge_old_audit_logs() procedure that moves rows
--      older than N days (default 730) to the archive in one atomic transaction.
--
-- SCHEDULING: run monthly via pg_cron to enforce rolling retention:
--   SELECT cron.schedule(
--     'monthly-audit-purge',
--     '0 3 1 * *',
--     $$SELECT purge_old_audit_logs()$$
--   );
-- Or via an OS cron calling psql:
--   0 3 1 * * psql -U medime_user -d medime_db -c "SELECT purge_old_audit_logs();"

-- ── 1. Retention policy comment ───────────────────────────────────────────────
COMMENT ON TABLE audit_logs IS
  'HIPAA/GDPR audit trail for all state-changing API requests. '
  'RETENTION: 730 days (2 years rolling) per privacy.html §Data Retention. '
  'Enforcement: run purge_old_audit_logs() monthly. '
  'Older rows are moved to audit_logs_archive (not hard-deleted) for a 30-day '
  'grace window before the archive itself can be truncated.';

-- ── 2. Archive table ──────────────────────────────────────────────────────────
-- No FKs: referenced users may have been deleted before archival runs.
-- Original id is preserved so cross-referenced audit records can be matched.
CREATE TABLE IF NOT EXISTS audit_logs_archive (
  id            UUID         NOT NULL,
  user_id       UUID,
  action        VARCHAR(100) NOT NULL,
  resource_type VARCHAR(100),
  resource_id   UUID,
  details       JSONB,
  ip_address    INET,
  created_at    TIMESTAMPTZ,
  archived_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE audit_logs_archive IS
  'Cold store for audit_logs rows older than the 730-day retention window. '
  'Populated by purge_old_audit_logs(). No FKs — records are self-contained. '
  'May be truncated or dropped after an additional grace period per legal review.';

-- ── 3. Archive table indexes ──────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_audit_logs_archive_created_at
  ON audit_logs_archive (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_audit_logs_archive_user
  ON audit_logs_archive (user_id);

-- ── 4. created_at index on live table ────────────────────────────────────────
-- The existing idx_audit_logs_user index is (user_id) only — it cannot satisfy
-- a full-table range scan WHERE created_at < cutoff without a user_id filter.
CREATE INDEX IF NOT EXISTS idx_audit_logs_created_at
  ON audit_logs (created_at);

-- ── 5. Purge procedure ────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION purge_old_audit_logs(
  retention_days INTEGER DEFAULT 730
) RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_cutoff      TIMESTAMPTZ := NOW() - make_interval(days => retention_days);
  v_purged_rows INTEGER;
BEGIN
  WITH moved AS (
    DELETE FROM audit_logs
    WHERE created_at < v_cutoff
    RETURNING
      id, user_id, action, resource_type, resource_id,
      details, ip_address, created_at
  )
  INSERT INTO audit_logs_archive (
    id, user_id, action, resource_type, resource_id,
    details, ip_address, created_at, archived_at
  )
  SELECT
    id, user_id, action, resource_type, resource_id,
    details, ip_address, created_at,
    NOW()
  FROM moved;

  GET DIAGNOSTICS v_purged_rows = ROW_COUNT;
  RETURN v_purged_rows;
END;
$$;

COMMENT ON FUNCTION purge_old_audit_logs(INTEGER) IS
  'Moves audit_logs rows older than retention_days (default 730 = 2 years) into '
  'audit_logs_archive in a single atomic transaction. '
  'Returns the number of rows purged. '
  'Safe to call repeatedly — already-purged rows are not in the live table. '
  'Schedule monthly, e.g. via pg_cron: '
  '  SELECT cron.schedule(''monthly-audit-purge'', ''0 3 1 * *'', '
  '    $$SELECT purge_old_audit_logs()$$);';
