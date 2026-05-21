-- Rollback 004: Remove seed test accounts
-- WARNING: Cascades on user_profiles, hospitals, doctors, pharmacies, labs,
-- subscriptions will fire. All linked appointments/records are also at risk.

DO $$
DECLARE
  test_emails TEXT[] := ARRAY[
    'sim.project2026@gmail.com',
    'admin.ops@medime-test.com',
    'admin.support@medime-test.com',
    'greenvalley.hospital@medime-test.com',
    'sunrise.hospital@medime-test.com',
    'metropolitan.hospital@medime-test.com',
    'dr.adam.smith@medime-test.com',
    'dr.sarah.lee@medime-test.com',
    'dr.james.patel@medime-test.com',
    'medcare.pharmacy@medime-test.com',
    'healthplus.pharmacy@medime-test.com',
    'metro.pharmacy@medime-test.com',
    'quicktest.lab@medime-test.com',
    'precisionlab@medime-test.com',
    'citylab@medime-test.com',
    'carol.white@medime-test.com',
    'bob.martinez@medime-test.com',
    'alice.johnson@medime-test.com'
  ];
  e TEXT;
  uid UUID;
BEGIN
  FOREACH e IN ARRAY test_emails LOOP
    SELECT id INTO uid FROM users WHERE email = e;
    IF uid IS NOT NULL THEN
      DELETE FROM subscriptions  WHERE user_id = uid;
      DELETE FROM hospitals      WHERE user_id = uid;
      DELETE FROM doctors        WHERE user_id = uid;
      DELETE FROM pharmacies     WHERE user_id = uid;
      DELETE FROM labs           WHERE user_id = uid;
      DELETE FROM user_profiles  WHERE user_id = uid;
      DELETE FROM users          WHERE id = uid;
    END IF;
  END LOOP;
END $$;
