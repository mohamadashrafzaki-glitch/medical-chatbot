-- Migration 056: purge orphan unverified patients with no profile
-- Safe to re-run: the DELETE is naturally idempotent — once orphan rows are
-- removed, subsequent runs match nothing and have no effect.

DELETE FROM users u
WHERE u.role = 'patient'
  AND u.is_email_verified = false
  AND NOT EXISTS (
    SELECT 1 FROM user_profiles p WHERE p.user_id = u.id
  );
