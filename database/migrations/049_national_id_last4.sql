-- Migration 049: store last-4 of patient national ID / SSN + id type
-- Safe to re-run (uses IF NOT EXISTS guards throughout)

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'user_profiles' AND column_name = 'national_id_last4'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN national_id_last4 VARCHAR(4);
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'user_profiles' AND column_name = 'id_type'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN id_type VARCHAR(20)
      CHECK (id_type IN ('national_id', 'ssn'));
  END IF;
END $$;
