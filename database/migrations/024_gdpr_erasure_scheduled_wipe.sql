-- Migration 021: Add scheduled_wipe_at to data_deletion_requests
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)
--
-- WHY: gdprPurge.js worker inferred the scheduled wipe time as
-- requested_at + 30 days at query time. This makes the scheduled time
-- explicit and auditable in the row itself, required for GDPR Article 17
-- compliance evidence and ops visibility.

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'data_deletion_requests'
      AND column_name = 'scheduled_wipe_at'
  ) THEN
    ALTER TABLE data_deletion_requests
      ADD COLUMN scheduled_wipe_at TIMESTAMPTZ DEFAULT NOW() + INTERVAL '30 days';
  END IF;
END $$;

-- Backfill existing rows
UPDATE data_deletion_requests
   SET scheduled_wipe_at = requested_at + INTERVAL '30 days'
 WHERE scheduled_wipe_at IS NULL;

-- Index for worker scan: WHERE scheduled_wipe_at <= NOW() AND status = 'pending'
CREATE INDEX IF NOT EXISTS idx_deletion_requests_scheduled_wipe
  ON data_deletion_requests (scheduled_wipe_at)
  WHERE status = 'pending';
