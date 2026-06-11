-- Migration 050: Seed 10 Cairo-based doctors with location data
-- Enables GPS city-filter (LOWER(dl.city) = 'cairo') for the app's doctor booking flow.
-- Idempotent: ON CONFLICT / WHERE NOT EXISTS guards throughout.
-- password123 → bcrypt cost 12 (same hash as migrations 044-045)

DO $$
DECLARE
  pw   TEXT := '$2a$12$frD.aMqV7UX5DL2dYSKiqOzBEm/dOUq0/yYtC2gCBqIDoAukH5BRa';
  uid  UUID;
  did  UUID;
  rec  RECORD;
BEGIN
  FOR rec IN
    SELECT * FROM (VALUES
      ('General Practice',   'Khaled',  'Hassan',       'dr.khaled.hassan@medime-test.com',     'CAIRO-D-001',  60, 'Maadi Medical Center',            'clinic',   'Maadi'),
      ('Cardiology',         'Nadia',   'Farouk',       'dr.nadia.farouk@medime-test.com',       'CAIRO-D-002', 150, 'Kasr El Aini Hospital',            'hospital', 'Garden City'),
      ('Orthopedics',        'Tarek',   'Ibrahim',      'dr.tarek.ibrahim@medime-test.com',      'CAIRO-D-003', 140, 'Al-Salam International Hospital',  'hospital', 'Heliopolis'),
      ('Dermatology',        'Salma',   'Mostafa',      'dr.salma.mostafa@medime-test.com',      'CAIRO-D-004', 110, 'Heliopolis Medical Center',         'clinic',   'Heliopolis'),
      ('ENT',                'Youssef', 'Mansour',      'dr.youssef.mansour@medime-test.com',    'CAIRO-D-005', 100, 'Saudi German Hospital Cairo',       'hospital', 'Maadi'),
      ('Pediatrics',         'Amira',   'Khalil',       'dr.amira.khalil@medime-test.com',       'CAIRO-D-006',  90, 'Ain Shams University Hospital',     'hospital', 'Ain Shams'),
      ('Gastroenterology',   'Mohamed', 'Saad',         'dr.mohamed.saad@medime-test.com',       'CAIRO-D-007', 140, 'Cairo Medical Center',              'clinic',   'Nasr City'),
      ('Neurology',          'Layla',   'Abdel-Rahman', 'dr.layla.abdelrahman@medime-test.com',  'CAIRO-D-008', 160, 'Nile Badrawi Hospital',             'hospital', 'Maadi'),
      ('Obstetrics',         'Hana',    'El-Masry',     'dr.hana.elmasry@medime-test.com',       'CAIRO-D-009', 120, 'El Safa Medical Center',            'clinic',   'Zamalek'),
      ('Psychiatry',         'Rami',    'Shawky',       'dr.rami.shawky@medime-test.com',        'CAIRO-D-010', 120, 'Cairo Specialized Hospital',        'hospital', 'Nasr City')
    ) AS t(spec, fn, ln, email, lic, price, facility, ftype, area)
  LOOP
    INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
      VALUES (rec.email, pw, 'doctor', true, true)
      ON CONFLICT (email) DO UPDATE
        SET password_hash = pw, is_active = true, is_email_verified = true
      RETURNING id INTO uid;

    INSERT INTO user_profiles (user_id, first_name, last_name)
      VALUES (uid, rec.fn, rec.ln)
      ON CONFLICT (user_id) DO NOTHING;

    did := NULL;
    INSERT INTO doctors (user_id, specialization, license_number, license_verified,
                         consultation_price, experience_years, is_available_today)
      VALUES (uid, rec.spec, rec.lic, 'verified', rec.price, 10, true)
      ON CONFLICT (user_id) DO NOTHING
      RETURNING id INTO did;

    IF did IS NULL THEN
      SELECT id INTO did FROM doctors WHERE user_id = uid;
    END IF;

    INSERT INTO doctor_locations (doctor_id, facility_name, facility_type, city, country, area, is_primary)
      SELECT did, rec.facility, rec.ftype, 'Cairo', 'Egypt', rec.area, true
      WHERE NOT EXISTS (
        SELECT 1 FROM doctor_locations dl
        WHERE dl.doctor_id = did AND dl.is_primary = true
      );

    INSERT INTO subscriptions (user_id, tier, is_active, features)
      SELECT uid, 'basic', true, '{"receive_requests":true}'
      WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

    RAISE NOTICE 'Migration 050: seeded % % % (%)', rec.spec, rec.fn, rec.ln, rec.email;
  END LOOP;

  INSERT INTO doctor_availability (doctor_id, day_of_week, start_time, end_time,
                                   slot_duration_minutes, is_active)
  SELECT d.id, dow, TIME '09:00', TIME '17:00', 30, true
  FROM doctors d
  CROSS JOIN generate_series(1, 5) AS dow
  WHERE d.license_number LIKE 'CAIRO-D-%'
    AND NOT EXISTS (
      SELECT 1 FROM doctor_availability da WHERE da.doctor_id = d.id
    );

  RAISE NOTICE 'Migration 050 complete: 10 Cairo doctors, locations + availability seeded';
END $$;
