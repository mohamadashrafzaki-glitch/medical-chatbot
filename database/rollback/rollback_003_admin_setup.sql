-- Rollback 003: Remove super-admin account inserted by migration 003
-- WARNING: This deletes the super-admin user and their profile.
-- The user_profiles row cascades via FK ON DELETE CASCADE.
-- Re-run 003_admin_setup.sql to restore the account.
-- Safe to re-run (DELETE on non-existent row is a no-op).

DELETE FROM users WHERE email = 'mohamed.ahmedmoussa@medime.dev';
-- user_profiles row is removed automatically via ON DELETE CASCADE on user_profiles.user_id FK.
