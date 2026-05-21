-- Rollback 007: Remove clinical workflow additions
-- WARNING: Drops followup_reminders and medical_histories tables (all data lost).
-- Also removes referral columns added in this migration and the double-booking index.

-- ── 4. Followup reminders
DROP INDEX  IF EXISTS idx_followup_reminders_pending;
DROP TABLE  IF EXISTS followup_reminders;

-- ── 3. Medical histories
DROP INDEX  IF EXISTS idx_medical_histories_patient;
DROP TABLE  IF EXISTS medical_histories;

-- ── 2. Referrals extensions
ALTER TABLE referrals
  DROP COLUMN IF EXISTS appointment_id,
  DROP COLUMN IF EXISTS type,
  DROP COLUMN IF EXISTS results_payload_url,
  DROP COLUMN IF EXISTS results_uploaded_at,
  DROP COLUMN IF EXISTS notes;

-- Drop the FK constraint added conditionally in 007
ALTER TABLE referrals DROP CONSTRAINT IF EXISTS fk_referrals_to_lab;

-- ── 1. Double-booking prevention index
DROP INDEX IF EXISTS idx_appointments_no_double_book;
