-- Rollback 007: Reverse clinical workflow migration
-- !! HIGH RISK !! Dropping medical_histories and followup_reminders loses all patient
-- clinical event records permanently. Confirm backup exists before running.
-- Confirm with data-protection officer per HIPAA requirements.
-- Safe to re-run (IF EXISTS guards throughout).

-- ── 4. Drop followup reminders ────────────────────────────────────────────────
DROP INDEX  IF EXISTS idx_followup_reminders_pending;
DROP TABLE  IF EXISTS followup_reminders;

-- ── 3. Drop medical histories ─────────────────────────────────────────────────
DROP INDEX  IF EXISTS idx_medical_histories_patient;
DROP TABLE  IF EXISTS medical_histories;

-- ── 2. Remove referral columns and FK ────────────────────────────────────────
ALTER TABLE referrals DROP CONSTRAINT IF EXISTS fk_referrals_to_lab;
ALTER TABLE referrals DROP COLUMN IF EXISTS notes;
ALTER TABLE referrals DROP COLUMN IF EXISTS results_uploaded_at;
ALTER TABLE referrals DROP COLUMN IF EXISTS results_payload_url;
ALTER TABLE referrals DROP COLUMN IF EXISTS type;
ALTER TABLE referrals DROP COLUMN IF EXISTS appointment_id;

-- ── 1. Remove double-booking index ───────────────────────────────────────────
DROP INDEX IF EXISTS idx_appointments_no_double_book;
