-- Rollback 008: Remove clinical tables safety-net additions
-- This is a safety-net migration that duplicates 007. Running this rollback after
-- 007_clinical_workflow_rollback.sql is a no-op (IF EXISTS guards all statements).
-- If 007 was NOT rolled back first, this script performs the same destructive drops.
-- WARNING: All followup_reminders and medical_histories data will be lost.

DROP INDEX  IF EXISTS idx_followup_reminders_pending;
DROP TABLE  IF EXISTS followup_reminders;

DROP INDEX  IF EXISTS idx_medical_histories_patient;
DROP TABLE  IF EXISTS medical_histories;

ALTER TABLE referrals
  DROP COLUMN IF EXISTS appointment_id,
  DROP COLUMN IF EXISTS type,
  DROP COLUMN IF EXISTS results_payload_url,
  DROP COLUMN IF EXISTS results_uploaded_at,
  DROP COLUMN IF EXISTS notes;

DROP INDEX IF EXISTS idx_appointments_no_double_book;
