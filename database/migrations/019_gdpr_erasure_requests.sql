-- Migration 019: gdpr_erasure_requests table for GDPR Article 17 erasure tracking
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)

CREATE TABLE IF NOT EXISTS gdpr_erasure_requests (
    id                UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id           UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    requested_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    scheduled_wipe_at TIMESTAMPTZ NOT NULL,
    wiped_at          TIMESTAMPTZ
);

-- Fast lookup by user (check for existing pending request)
CREATE INDEX IF NOT EXISTS idx_gdpr_erasure_user_id
    ON gdpr_erasure_requests (user_id);

-- Scheduler queries: find all due wipes (scheduled_wipe_at <= NOW() AND wiped_at IS NULL)
CREATE INDEX IF NOT EXISTS idx_gdpr_erasure_scheduled_wipe_at
    ON gdpr_erasure_requests (scheduled_wipe_at)
    WHERE wiped_at IS NULL;
