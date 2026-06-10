-- Migration 044: Seed one verified doctor per specialty + availability backfill
-- Specialty universe = triage-engine fused index top_specialty values (19) + Pediatrics = 20.
-- Guarantees DoctorBot triage routing always resolves to a bookable doctor.
-- password123 → bcrypt cost 12 (same constant as migration 004)
-- Idempotent: per-specialty IF NOT EXISTS guard + ON CONFLICT guards throughout.
-- NOT production-gated: roster + schedules are required on the live environment.

DO $$
DECLARE
  pw  TEXT := '$2a$12$frD.aMqV7UX5DL2dYSKiqOzBEm/dOUq0/yYtC2gCBqIDoAukH5BRa';
  uid UUID;
  rec RECORD;
BEGIN
  FOR rec IN
    SELECT * FROM (VALUES
      -- dr.adam.smith reassigned to Cardiology on live; GP gets a dedicated account
      ('General Practice',   'Ethan',   'Brooks',    'dr.ethan.brooks@medime-test.com',    'TEST-D-121',  60),
      ('Cardiology',         'Sarah',   'Lee',       'dr.sarah.lee@medime-test.com',       'TEST-D-002', 150),
      ('Pediatrics',         'James',   'Patel',     'dr.james.patel@medime-test.com',     'TEST-D-003',  90),
      ('Dermatology',        'Olivia',  'Bennett',   'dr.olivia.bennett@medime-test.com',  'TEST-D-104', 110),
      ('ENT',                'Marcus',  'Nguyen',    'dr.marcus.nguyen@medime-test.com',   'TEST-D-105', 100),
      ('Endocrinology',      'Priya',   'Sharma',    'dr.priya.sharma@medime-test.com',    'TEST-D-106', 130),
      ('Gastroenterology',   'Daniel',  'Costa',     'dr.daniel.costa@medime-test.com',    'TEST-D-107', 140),
      ('Hematology',         'Amira',   'Hassan',    'dr.amira.hassan@medime-test.com',    'TEST-D-108', 140),
      ('Infectious Disease', 'Victor',  'Okafor',    'dr.victor.okafor@medime-test.com',   'TEST-D-109', 120),
      ('Medical Genetics',   'Elena',   'Petrova',   'dr.elena.petrova@medime-test.com',   'TEST-D-110', 160),
      ('Neonatology',        'Hannah',  'Kim',       'dr.hannah.kim@medime-test.com',      'TEST-D-111', 150),
      ('Nephrology/Urology', 'Omar',    'Farouk',    'dr.omar.farouk@medime-test.com',     'TEST-D-112', 130),
      ('Neurology',          'Sofia',   'Rossi',     'dr.sofia.rossi@medime-test.com',     'TEST-D-113', 160),
      ('Obstetrics',         'Grace',   'Mwangi',    'dr.grace.mwangi@medime-test.com',    'TEST-D-114', 120),
      ('Oncology',           'Thomas',  'Weber',     'dr.thomas.weber@medime-test.com',    'TEST-D-115', 180),
      ('Ophthalmology',      'Lina',    'Haddad',    'dr.lina.haddad@medime-test.com',     'TEST-D-116', 110),
      ('Orthopedics',        'Carlos',  'Mendoza',   'dr.carlos.mendoza@medime-test.com',  'TEST-D-117', 140),
      ('Psychiatry',         'Nora',    'Lindqvist', 'dr.nora.lindqvist@medime-test.com',  'TEST-D-118', 120),
      ('Pulmonology',        'Ahmed',   'Salem',     'dr.ahmed.salem@medime-test.com',     'TEST-D-119', 130),
      ('Vascular Surgery',   'Isabelle','Moreau',    'dr.isabelle.moreau@medime-test.com', 'TEST-D-120', 170)
    ) AS t(spec, fn, ln, email, lic, price)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM doctors WHERE specialization = rec.spec) THEN
      INSERT INTO users (email, password_hash, role, is_active, is_email_verified)
        VALUES (rec.email, pw, 'doctor', true, true)
        ON CONFLICT (email) DO UPDATE
          SET password_hash = pw, is_active = true, is_email_verified = true
        RETURNING id INTO uid;

      INSERT INTO user_profiles (user_id, first_name, last_name)
        VALUES (uid, rec.fn, rec.ln)
        ON CONFLICT (user_id) DO NOTHING;

      INSERT INTO doctors (user_id, specialization, license_number, license_verified,
                           consultation_price, experience_years, is_available_today)
        VALUES (uid, rec.spec, rec.lic, 'verified', rec.price, 10, true)
        ON CONFLICT (user_id) DO NOTHING;

      INSERT INTO subscriptions (user_id, tier, is_active, features)
        SELECT uid, 'basic', true, '{"receive_requests":true}'
        WHERE NOT EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid);

      RAISE NOTICE 'Migration 044: seeded % doctor (%)', rec.spec, rec.email;
    END IF;
  END LOOP;

  -- Availability backfill: every doctor with zero schedule rows gets
  -- Mon-Fri (day_of_week 1-5) 09:00-17:00, 30-minute slots.
  INSERT INTO doctor_availability (doctor_id, day_of_week, start_time, end_time,
                                   slot_duration_minutes, is_active)
  SELECT d.id, dow, TIME '09:00', TIME '17:00', 30, true
  FROM doctors d
  CROSS JOIN generate_series(1, 5) AS dow
  WHERE NOT EXISTS (
    SELECT 1 FROM doctor_availability da WHERE da.doctor_id = d.id
  );

  -- Verified seed doctors are marked bookable today.
  UPDATE doctors SET is_available_today = true WHERE license_verified = 'verified';

  RAISE NOTICE 'Migration 044 complete: % specialties, % availability rows',
    (SELECT COUNT(DISTINCT specialization) FROM doctors),
    (SELECT COUNT(*) FROM doctor_availability);
END $$;
