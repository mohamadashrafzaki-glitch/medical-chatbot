-- Migration 003: Hardcode super admin in DB
-- Password: Asamousa@1 (bcrypt cost 12)
-- Run once; idempotent via ON CONFLICT DO UPDATE

INSERT INTO users (email, password_hash, role, preferred_language, is_active, is_email_verified)
VALUES (
  'moussa03mohamed@gmail.com',
  '$2a$12$2imBRRiKZ9cRJXC3i0ik2OSnA39iQMBGF6sWyb1H0gJ.BmSpttnuu',
  'admin',
  'en',
  true,
  true
)
ON CONFLICT (email) DO UPDATE
  SET role = 'admin',
      is_active = true,
      is_email_verified = true;

-- Ensure profile exists
INSERT INTO user_profiles (user_id, first_name, last_name, phone, city, country)
SELECT id, 'Moussa', 'Mohamed', NULL, NULL, NULL
FROM users WHERE email = 'moussa03mohamed@gmail.com'
ON CONFLICT (user_id) DO NOTHING;
