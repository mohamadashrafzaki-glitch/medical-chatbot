-- Migration 002: Email Verification & MFA columns
ALTER TABLE users
  ADD COLUMN IF NOT EXISTS is_email_verified     BOOLEAN      NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS mfa_enabled           BOOLEAN      NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS mfa_secret_encrypted  TEXT,
  ADD COLUMN IF NOT EXISTS mfa_preference        VARCHAR(20)  NOT NULL DEFAULT 'none',
  ADD COLUMN IF NOT EXISTS email_verification_code         VARCHAR(6),
  ADD COLUMN IF NOT EXISTS email_verification_expires_at   TIMESTAMPTZ;

-- Existing users are treated as already verified so they aren't locked out
UPDATE users SET is_email_verified = TRUE WHERE is_email_verified = FALSE;
