-- Rollback 008: Reverse safety-net migration (idempotent repeat of 007 structures)
-- Migration 008 only adds structures already covered by 007.
-- If 007 was rolled back, this script is a no-op (IF EXISTS guards).
-- If 007 was NOT rolled back first, use rollback_007 instead — it covers the same objects.
-- !! HIGH RISK !! Same data-loss warnings as rollback_007 apply.
-- Safe to re-run (IF EXISTS guards throughout).

DROP INDEX  IF EXISTS idx_followup_reminders_pending;
DROP TABLE  IF EXISTS followup_reminders;

DROP INDEX  IF EXISTS idx_medical_histories_patient;
DROP TABLE  IF EXISTS medical_histories;

DROP INDEX  IF EXISTS idx_appointments_no_double_book;

ALTER TABLE referrals DROP COLUMN IF EXISTS notes;
ALTER TABLE referrals DROP COLUMN IF EXISTS results_uploaded_at;
ALTER TABLE referrals DROP COLUMN IF EXISTS results_payload_url;
ALTER TABLE referrals DROP COLUMN IF EXISTS type;
ALTER TABLE referrals DROP COLUMN IF EXISTS appointment_id;
