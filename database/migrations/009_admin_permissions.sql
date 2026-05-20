-- Migration 009: admin_permissions JSON column for sub-admin access control
ALTER TABLE users ADD COLUMN IF NOT EXISTS admin_permissions JSONB DEFAULT '{}';
