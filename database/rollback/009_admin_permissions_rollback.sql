-- Rollback 009: Remove admin_permissions column
-- WARNING: All stored sub-admin permission configurations will be permanently lost.

ALTER TABLE users DROP COLUMN IF EXISTS admin_permissions;
