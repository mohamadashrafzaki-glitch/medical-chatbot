-- Rollback 004: Remove all test accounts seeded by migration 004
-- Cascades remove user_profiles, doctors, hospitals, pharmacies, labs, subscriptions rows
-- via ON DELETE CASCADE FKs defined in schema.sql.
-- Safe to re-run (DELETEs on missing rows are no-ops).

DELETE FROM users WHERE email IN (
  -- Admin accounts
  'sim.project2026@gmail.com',
  'admin.ops@medime-test.com',
  'admin.support@medime-test.com',
  -- Hospitals
  'greenvalley.hospital@medime-test.com',
  'sunrise.hospital@medime-test.com',
  'metropolitan.hospital@medime-test.com',
  -- Doctors
  'dr.adam.smith@medime-test.com',
  'dr.sarah.lee@medime-test.com',
  'dr.james.patel@medime-test.com',
  -- Pharmacies
  'medcare.pharmacy@medime-test.com',
  'healthplus.pharmacy@medime-test.com',
  'metro.pharmacy@medime-test.com',
  -- Labs
  'quicktest.lab@medime-test.com',
  'precisionlab@medime-test.com',
  'citylab@medime-test.com',
  -- Patients
  'carol.white@medime-test.com',
  'bob.martinez@medime-test.com',
  'alice.johnson@medime-test.com'
);
