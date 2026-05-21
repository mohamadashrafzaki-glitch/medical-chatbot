-- Rollback 005: Remove roles[] column added by migration 005
-- WARNING: Any app code reading users.roles breaks immediately after this drop.
-- Redeploy backend to a tag before migration 005 before or immediately after running this.
-- Safe to re-run (IF EXISTS guard).

ALTER TABLE users DROP COLUMN IF EXISTS roles;
