-- Migration 005: Add roles[] array for multi-role support
ALTER TABLE users ADD COLUMN IF NOT EXISTS roles TEXT[] DEFAULT '{}';
UPDATE users SET roles = ARRAY[role] WHERE roles = '{}' OR roles IS NULL;
