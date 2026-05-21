-- Rollback 003: Remove hardcoded super admin account
-- WARNING: This deletes the super admin user and their profile. Cascades may remove
-- associated data depending on foreign key constraints.

-- Remove the super admin account seeded by migration 003.
-- Pass admin email as psql variable: psql -v admin_email='...' -f 003_admin_setup_rollback.sql

DELETE FROM user_profiles
  WHERE user_id = (SELECT id FROM users WHERE email = :'admin_email');

DELETE FROM users WHERE email = :'admin_email';
