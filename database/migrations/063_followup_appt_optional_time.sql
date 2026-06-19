-- Migration 060: appointments.start_time nullable (time-optional follow-ups)
-- Safe to re-run
-- (File slot 063: 060-062 already taken; logical migration id 060 per FEAT-FOLLOWUP-APPT-DB-001)

DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'appointments'
      AND column_name = 'start_time'
      AND is_nullable = 'NO'
  ) THEN
    ALTER TABLE appointments ALTER COLUMN start_time DROP NOT NULL;
  END IF;
END $$;
