-- Rollback 005: Remove multi-role array column
-- WARNING: All roles[] data will be permanently lost.

ALTER TABLE users DROP COLUMN IF EXISTS roles;
