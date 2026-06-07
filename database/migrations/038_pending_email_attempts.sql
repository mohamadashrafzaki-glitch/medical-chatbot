-- Migration 038: per-user brute-force counter for email-change OTP verification
ALTER TABLE users
  ADD COLUMN IF NOT EXISTS pending_email_attempts SMALLINT NOT NULL DEFAULT 0;
