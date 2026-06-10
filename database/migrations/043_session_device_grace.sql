-- Migration 043: per-device session identity + refresh rotation grace window
-- Safe to re-run

ALTER TABLE user_sessions ADD COLUMN IF NOT EXISTS device_id TEXT;
ALTER TABLE user_sessions ADD COLUMN IF NOT EXISTS prev_refresh_token_hash VARCHAR(64);
ALTER TABLE user_sessions ADD COLUMN IF NOT EXISTS prev_rotated_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_user_sessions_user_device ON user_sessions(user_id, device_id);
