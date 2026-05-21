-- Rollback 002: Remove Email Verification & MFA columns from users
-- WARNING: The UPDATE in migration 002 set is_email_verified=TRUE for all existing users.
-- That original false/true state is not recoverable here — take a backup first.
-- Safe to re-run (IF EXISTS guards throughout).

ALTER TABLE users DROP COLUMN IF EXISTS email_verification_expires_at;
ALTER TABLE users DROP COLUMN IF EXISTS email_verification_code;
ALTER TABLE users DROP COLUMN IF EXISTS mfa_preference;
ALTER TABLE users DROP COLUMN IF EXISTS mfa_secret_encrypted;
ALTER TABLE users DROP COLUMN IF EXISTS mfa_enabled;
ALTER TABLE users DROP COLUMN IF EXISTS is_email_verified;
