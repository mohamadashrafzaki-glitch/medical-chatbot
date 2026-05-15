-- Migration 006: pending email change fields
ALTER TABLE users
  ADD COLUMN IF NOT EXISTS pending_email            TEXT,
  ADD COLUMN IF NOT EXISTS pending_email_code       VARCHAR(6),
  ADD COLUMN IF NOT EXISTS pending_email_expires_at TIMESTAMPTZ;
