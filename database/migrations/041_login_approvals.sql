-- Migration 041: login_approvals (device-approval login gate)
-- Safe to re-run

CREATE TABLE IF NOT EXISTS login_approvals (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    status VARCHAR(10) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','denied','expired')),
    device_fingerprint TEXT,
    ip VARCHAR(45),
    user_agent TEXT,
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_login_approvals_user_status ON login_approvals(user_id, status);
