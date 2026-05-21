-- Rollback 002: Remove Email Verification & MFA columns
-- WARNING: This will permanently delete MFA and email verification data for all users.

ALTER TABLE users
  DROP COLUMN IF EXISTS is_email_verified,
  DROP COLUMN IF EXISTS mfa_enabled,
  DROP COLUMN IF EXISTS mfa_secret_encrypted,
  DROP COLUMN IF EXISTS mfa_preference,
  DROP COLUMN IF EXISTS email_verification_code,
  DROP COLUMN IF EXISTS email_verification_expires_at;
