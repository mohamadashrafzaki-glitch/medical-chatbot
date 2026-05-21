-- Rollback 009: Remove admin_permissions JSONB column added by migration 009
-- WARNING: All sub-admin permission configurations are permanently lost.
-- The access control UI will fail until a compatible backend is deployed.
-- Safe to re-run (IF EXISTS guard).

ALTER TABLE users DROP COLUMN IF EXISTS admin_permissions;
