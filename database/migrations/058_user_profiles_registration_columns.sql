-- 058_user_profiles_registration_columns.sql
-- Restores the patient-registration columns (originally migration 025) that are
-- missing on installs which never applied that migration. The /api/auth/register
-- handler and the multi-step patient-registration flow both INSERT/UPDATE these
-- columns; their absence caused a hard 500:
--   column "biological_sex" of relation "user_profiles" does not exist
--
-- Idempotent: every column uses ADD COLUMN IF NOT EXISTS; the CHECK constraints
-- are catalog-guarded so a re-run is a no-op. Mirrors schema.sql user_profiles.

ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS biological_sex VARCHAR(10);
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS national_id_encrypted TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS identity_verified BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS identity_verified_at TIMESTAMPTZ;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS street_address VARCHAR(500);
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS governorate_or_state VARCHAR(100);
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS known_allergies_encrypted TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS current_medications_encrypted TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS chronic_conditions_encrypted TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS registration_step_completed SMALLINT DEFAULT NULL;

-- biological_sex CHECK set (matches schema.sql + normalizeBiologicalSex in auth.routes.js)
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'user_profiles_biological_sex_check'
      AND conrelid = 'user_profiles'::regclass
  ) THEN
    ALTER TABLE user_profiles
      ADD CONSTRAINT user_profiles_biological_sex_check
      CHECK (biological_sex IN ('male', 'female', 'intersex', 'undisclosed'));
  END IF;
END $$;

-- id_type CHECK set — column already exists live (migration 049) but the constraint
-- may be absent on installs that added the column without it.
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'user_profiles_id_type_check'
      AND conrelid = 'user_profiles'::regclass
  ) THEN
    ALTER TABLE user_profiles
      ADD CONSTRAINT user_profiles_id_type_check
      CHECK (id_type IN ('national_id', 'ssn'));
  END IF;
END $$;
