-- Migration 045: Add a second General Practice doctor
-- GP is the highest-volume triage fallback specialty; two doctors give
-- booking slot headroom. Same conventions as migration 044. Idempotent.

DO $$
DECLARE
  pw  TEXT := '$2a$12$frD.aMqV7UX5DL2dYSKiqOzBEm/dOUq0/yYtC2gCBqIDoAukH5BRa';
  uid UUID;
BEGIN
  INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
    VALUES ('dr.laura.evans@medime-test.com', pw, 'doctor', true, true)
    ON CONFLICT (email) DO UPDATE
      SET password_hash = pw, is_active = true, is_email_verified = true
    RETURNING id INTO uid;

  INSERT INTO user_profiles (user_id, first_name, last_name)
    VALUES (uid, 'Laura', 'Evans')
    ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO doctors (user_id, specialization, license_number, license_verified,
                       consultation_price, experience_years, is_available_today)
    VALUES (uid, 'General Practice', 'TEST-D-122', 'verified', 60, 8, true)
    ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO subscriptions (user_id, tier, is_active, features)
    SELECT uid, 'basic', true, '{"receive_requests":true}'
    WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

  -- Mon-Fri 09:00-17:00, 30-minute slots (only if no schedule yet)
  INSERT INTO doctor_availability (doctor_id, day_of_week, start_time, end_time,
                                   slot_duration_minutes, is_active)
  SELECT d.id, dow, TIME '09:00', TIME '17:00', 30, true
  FROM doctors d
  CROSS JOIN generate_series(1, 5) AS dow
  WHERE d.user_id = uid
    AND NOT EXISTS (SELECT 1 FROM doctor_availability da WHERE da.doctor_id = d.id);

  RAISE NOTICE 'Migration 045 complete: dr.laura.evans (General Practice) seeded';
END $$;
