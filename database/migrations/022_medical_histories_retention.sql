-- Migration 019: medical_histories retention policy and archive infrastructure
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)
--
-- WHY: medical_histories is append-only with no archival policy.  Without one
-- the table grows without bound and cannot be partitioned later without complex
-- data migration.  This migration:
--   1. Documents the 7-year HIPAA-compliant retention policy on the live table.
--   2. Creates a cold-store archive table (no FKs — referenced rows may be gone
--      by the time archival runs).
--   3. Adds a bare event_date index to support efficient range scans during
--      archival without touching the existing (patient_id, event_date DESC) index.
--   4. Provides an idempotent archive_old_medical_histories() procedure that
--      moves rows older than N years (default 7) to the archive table in one
--      atomic DELETE … RETURNING … INSERT.
--
-- PARTITIONING NOTE: If the live row-count exceeds ~10M rows, convert to
-- RANGE PARTITION BY YEAR on event_date.  That requires:
--   a. Rename medical_histories → medical_histories_old
--   b. CREATE TABLE medical_histories (…same DDL…) PARTITION BY RANGE (event_date)
--   c. CREATE TABLE medical_histories_YYYY
--        PARTITION OF medical_histories
--        FOR VALUES FROM ('YYYY-01-01') TO ('YYYY+1-01-01');
--   d. INSERT INTO medical_histories SELECT * FROM medical_histories_old;
--   e. Remove medical_histories_old after verifying row counts match.
-- The PK must include event_date (UUID alone is not sufficient as a partition key
-- in PG ≥ 10).  Coordinate with the application layer before executing.

-- ── 1. Retention policy comment ───────────────────────────────────────────────
COMMENT ON TABLE medical_histories IS
  'Immutable append-only patient event log. '
  'RETENTION: 7 years from event_date per HIPAA 45 CFR §164.530(j) (6-year '
  'minimum) and prevailing US state requirements for adult records. '
  'Archival: run archive_old_medical_histories() annually to move expired rows '
  'to medical_histories_archive. '
  'Scale trigger: if live row-count > 10 000 000 convert to RANGE PARTITION '
  'BY YEAR — see comment at top of migration 018.';

-- ── 2. Archive table ──────────────────────────────────────────────────────────
-- No FKs: referenced users/appointments/referrals may have been deleted before
-- archival runs.  Original id is preserved for audit trail lookups.
CREATE TABLE IF NOT EXISTS medical_histories_archive (
  id             UUID        NOT NULL,
  patient_id     UUID        NOT NULL,
  event_type     VARCHAR(30) NOT NULL,
  event_date     DATE        NOT NULL,
  appointment_id UUID,
  referral_id    UUID,
  doctor_name    VARCHAR(200),
  diagnosis      TEXT,
  notes          TEXT,
  document_url   TEXT,
  created_at     TIMESTAMPTZ,
  archived_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE medical_histories_archive IS
  'Cold store for medical_histories rows older than the retention window. '
  'Populated by archive_old_medical_histories(). No FKs — rows are self-contained '
  'audit records whose referenced entities may have been purged.';

-- ── 3. Archive table indexes ──────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_mh_archive_patient_date
  ON medical_histories_archive (patient_id, event_date DESC);

CREATE INDEX IF NOT EXISTS idx_mh_archive_archived_at
  ON medical_histories_archive (archived_at DESC);

-- ── 4. Bare event_date index on live table ───────────────────────────────────
-- The existing (patient_id, event_date DESC) index cannot satisfy a full-table
-- range scan like WHERE event_date < cutoff without a patient_id filter.
CREATE INDEX IF NOT EXISTS idx_medical_histories_event_date
  ON medical_histories (event_date);

-- ── 5. Archival procedure ─────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION archive_old_medical_histories(
  retention_years INTEGER DEFAULT 7
) RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_cutoff        DATE    := CURRENT_DATE - make_interval(years => retention_years);
  v_archived_rows INTEGER;
BEGIN
  WITH moved AS (
    DELETE FROM medical_histories
    WHERE event_date < v_cutoff
    RETURNING
      id, patient_id, event_type, event_date,
      appointment_id, referral_id, doctor_name,
      diagnosis, notes, document_url, created_at
  )
  INSERT INTO medical_histories_archive (
    id, patient_id, event_type, event_date,
    appointment_id, referral_id, doctor_name,
    diagnosis, notes, document_url, created_at,
    archived_at
  )
  SELECT
    id, patient_id, event_type, event_date,
    appointment_id, referral_id, doctor_name,
    diagnosis, notes, document_url, created_at,
    NOW()
  FROM moved;

  GET DIAGNOSTICS v_archived_rows = ROW_COUNT;
  RETURN v_archived_rows;
END;
$$;

COMMENT ON FUNCTION archive_old_medical_histories(INTEGER) IS
  'Moves medical_histories rows older than retention_years (default 7) into '
  'medical_histories_archive in a single atomic transaction. '
  'Returns the number of rows archived. '
  'Safe to call repeatedly — rows already archived are not in the live table. '
  'Schedule annually, e.g. via pg_cron: '
  '  SELECT cron.schedule(''annual-mh-archive'', ''0 2 1 1 *'', '
  '    $$SELECT archive_old_medical_histories()$$);';
