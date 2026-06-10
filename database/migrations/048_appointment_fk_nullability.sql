-- Migration 048: make appointments.patient_id and appointments.doctor_id nullable
-- with ON DELETE SET NULL so deleting a user/doctor preserves appointment records
-- for audit/trackability instead of cascade-destroying them.
-- Safe to re-run

DO $$ BEGIN
  -- patient_id: drop NOT NULL + swap CASCADE → SET NULL
  ALTER TABLE appointments ALTER COLUMN patient_id DROP NOT NULL;
EXCEPTION WHEN others THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE appointments DROP CONSTRAINT IF EXISTS appointments_patient_id_fkey;
EXCEPTION WHEN others THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE appointments ADD CONSTRAINT appointments_patient_id_fkey
    FOREIGN KEY (patient_id) REFERENCES users(id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- doctor_id: drop NOT NULL + swap CASCADE → SET NULL
DO $$ BEGIN
  ALTER TABLE appointments ALTER COLUMN doctor_id DROP NOT NULL;
EXCEPTION WHEN others THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE appointments DROP CONSTRAINT IF EXISTS appointments_doctor_id_fkey;
EXCEPTION WHEN others THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE appointments ADD CONSTRAINT appointments_doctor_id_fkey
    FOREIGN KEY (doctor_id) REFERENCES doctors(id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
