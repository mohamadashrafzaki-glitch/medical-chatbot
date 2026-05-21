-- Rollback 006: Remove pending email-change columns added by migration 006
-- Safe to re-run (IF EXISTS guards throughout).

ALTER TABLE users DROP COLUMN IF EXISTS pending_email_expires_at;
ALTER TABLE users DROP COLUMN IF EXISTS pending_email_code;
ALTER TABLE users DROP COLUMN IF EXISTS pending_email;
