-- Migration 017: cookie_consents audit table for GDPR/PECR compliance
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)

CREATE TABLE IF NOT EXISTS cookie_consents (
    id                  UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id             UUID        REFERENCES users(id) ON DELETE SET NULL,
    session_id          TEXT,
    categories_accepted TEXT[]      NOT NULL DEFAULT '{}',
    consented_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ip_address          TEXT,
    user_agent          TEXT,
    policy_version      TEXT        NOT NULL DEFAULT '1.0',
    withdrawn_at        TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_cookie_consents_user_id
    ON cookie_consents (user_id)
    WHERE user_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_cookie_consents_consented_at
    ON cookie_consents (consented_at DESC);
