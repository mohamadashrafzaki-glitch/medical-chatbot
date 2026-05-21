-- Rollback 006: Remove pending email change columns
-- WARNING: Any in-progress email change requests will be permanently lost.

ALTER TABLE users
  DROP COLUMN IF EXISTS pending_email,
  DROP COLUMN IF EXISTS pending_email_code,
  DROP COLUMN IF EXISTS pending_email_expires_at;
