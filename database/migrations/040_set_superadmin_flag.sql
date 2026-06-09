-- Migration 040: Grant is_super_admin to the hardcoded super admin.
-- 003_admin_setup seeded the account but never set the flag (added later in 035).
-- Idempotent: safe to re-run.
UPDATE users SET is_super_admin = true
WHERE email = 'mohamed.ahmedmoussa@medime.dev';
