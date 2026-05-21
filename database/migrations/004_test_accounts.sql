-- Migration 004: Seed test accounts + admin accounts
-- password123 → bcrypt cost 12: $2a$12$frD.aMqV7UX5DL2dYSKiqOzBEm/dOUq0/yYtC2gCBqIDoAukH5BRa
-- Idempotent: ON CONFLICT DO UPDATE resets password so accounts always work
-- Gated: skips automatically when app.env = 'production' (set via PGOPTIONS by deploy.sh)
-- Safe to re-run (uses IF NOT EXISTS / ON CONFLICT guards throughout)

DO $$
DECLARE
  pw TEXT := '$2a$12$frD.aMqV7UX5DL2dYSKiqOzBEm/dOUq0/yYtC2gCBqIDoAukH5BRa';
  uid UUID;
BEGIN
  IF current_setting('app.env', true) = 'production' THEN
    RAISE NOTICE 'Migration 004: skipping test accounts (app.env = production)';
    RETURN;
  END IF;

-- ─── ADMIN ACCOUNTS ──────────────────────────────────────────────────────────

  -- sim.project2026@gmail.com
  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('sim.project2026@gmail.com', pw, 'admin', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, role = 'admin', is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name)
    VALUES (uid, 'Sim', 'Project')
    ON CONFLICT (user_id) DO NOTHING;

  -- admin.ops@medime-test.com
  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('admin.ops@medime-test.com', pw, 'admin', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, role = 'admin', is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name)
    VALUES (uid, 'Admin', 'Ops')
    ON CONFLICT (user_id) DO NOTHING;

  -- admin.support@medime-test.com
  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('admin.support@medime-test.com', pw, 'admin', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, role = 'admin', is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name)
    VALUES (uid, 'Admin', 'Support')
    ON CONFLICT (user_id) DO NOTHING;

-- ─── HOSPITALS ───────────────────────────────────────────────────────────────

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('greenvalley.hospital@medime-test.com', pw, 'hospital', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Green Valley', 'Hospital') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO hospitals (user_id, name, license_number) VALUES (uid, 'Green Valley Hospital', 'TEST-H-001') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('sunrise.hospital@medime-test.com', pw, 'hospital', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Sunrise', 'Hospital') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO hospitals (user_id, name, license_number) VALUES (uid, 'Sunrise Hospital', 'TEST-H-002') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('metropolitan.hospital@medime-test.com', pw, 'hospital', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Metropolitan', 'Hospital') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO hospitals (user_id, name, license_number) VALUES (uid, 'Metropolitan Hospital', 'TEST-H-003') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

-- ─── DOCTORS ─────────────────────────────────────────────────────────────────

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('dr.adam.smith@medime-test.com', pw, 'doctor', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Adam', 'Smith') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO doctors (user_id, specialization, license_number) VALUES (uid, 'General Practice', 'TEST-D-001') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('dr.sarah.lee@medime-test.com', pw, 'doctor', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Sarah', 'Lee') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO doctors (user_id, specialization, license_number) VALUES (uid, 'Cardiology', 'TEST-D-002') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('dr.james.patel@medime-test.com', pw, 'doctor', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'James', 'Patel') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO doctors (user_id, specialization, license_number) VALUES (uid, 'Pediatrics', 'TEST-D-003') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

-- ─── PHARMACIES ──────────────────────────────────────────────────────────────

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('medcare.pharmacy@medime-test.com', pw, 'pharmacy', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'MedCare', 'Pharmacy') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO pharmacies (user_id, name, license_number) VALUES (uid, 'MedCare Pharmacy', 'TEST-P-001') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('healthplus.pharmacy@medime-test.com', pw, 'pharmacy', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'HealthPlus', 'Pharmacy') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO pharmacies (user_id, name, license_number) VALUES (uid, 'HealthPlus Pharmacy', 'TEST-P-002') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('metro.pharmacy@medime-test.com', pw, 'pharmacy', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Metro', 'Pharmacy') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO pharmacies (user_id, name, license_number) VALUES (uid, 'Metro Pharmacy', 'TEST-P-003') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

-- ─── LABS ────────────────────────────────────────────────────────────────────

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('quicktest.lab@medime-test.com', pw, 'lab', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'QuickTest', 'Lab') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO labs (user_id, name, license_number, available_services) VALUES (uid, 'QuickTest Lab', 'TEST-L-001', '{}') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('precisionlab@medime-test.com', pw, 'lab', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Precision', 'Lab') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO labs (user_id, name, license_number, available_services) VALUES (uid, 'Precision Lab', 'TEST-L-002', '{}') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('citylab@medime-test.com', pw, 'lab', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'City', 'Lab') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO labs (user_id, name, license_number, available_services) VALUES (uid, 'City Lab', 'TEST-L-003', '{}') ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO subscriptions (user_id, tier, is_active, features) SELECT uid, 'basic', true, '{"receive_requests":true}' WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

-- ─── PATIENTS ────────────────────────────────────────────────────────────────

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('carol.white@medime-test.com', pw, 'patient', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Carol', 'White') ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('bob.martinez@medime-test.com', pw, 'patient', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Bob', 'Martinez') ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('alice.johnson@medime-test.com', pw, 'patient', true, true)
    ON CONFLICT (email) DO UPDATE SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;
  INSERT INTO user_profiles (user_id, first_name, last_name) VALUES (uid, 'Alice', 'Johnson') ON CONFLICT (user_id) DO NOTHING;

END $$;
