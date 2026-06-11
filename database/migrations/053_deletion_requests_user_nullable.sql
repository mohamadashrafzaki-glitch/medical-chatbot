-- 053: data_deletion_requests.user_id — drop NOT NULL.
-- Migration 036 set the FK to ON DELETE SET NULL, but the column kept its
-- NOT NULL constraint, so an actual user deletion would error at runtime.
-- Idempotent: DROP NOT NULL is a no-op if already nullable.

DO $$
BEGIN
  IF to_regclass('data_deletion_requests') IS NOT NULL THEN
    ALTER TABLE data_deletion_requests ALTER COLUMN user_id DROP NOT NULL;
  END IF;
END $$;
