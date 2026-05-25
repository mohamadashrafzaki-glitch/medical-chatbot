-- Migration 018: Add CHECK constraint to admin_permissions JSONB column
-- Prevents malformed (non-object) JSON from being stored in admin_permissions.
-- Uses IS JSON OBJECT predicate (PostgreSQL 16+).
-- NULL values are allowed (CHECK constraints do not block NULL; column has no NOT NULL).
-- Safe to re-run (uses IF NOT EXISTS guards throughout)

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM   information_schema.table_constraints
    WHERE  constraint_name = 'check_admin_permissions_is_object'
      AND  table_name      = 'users'
      AND  constraint_type = 'CHECK'
  ) THEN
    ALTER TABLE users
      ADD CONSTRAINT check_admin_permissions_is_object
      CHECK (admin_permissions IS JSON OBJECT);
  END IF;
END $$;
