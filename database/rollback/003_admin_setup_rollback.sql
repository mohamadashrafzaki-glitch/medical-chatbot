-- Rollback 003: Remove hardcoded super admin account
-- WARNING: This deletes the super admin user and their profile. Cascades may remove
-- associated data depending on foreign key constraints.

DELETE FROM user_profiles
  WHERE user_id = (SELECT id FROM users WHERE email = 'mohamed.ahmedmoussa@medime.dev');

DELETE FROM users WHERE email = 'mohamed.ahmedmoussa@medime.dev';
