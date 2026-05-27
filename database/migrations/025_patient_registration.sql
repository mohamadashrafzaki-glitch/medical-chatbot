-- Migration 010: Multi-step patient registration session state
-- All DDL uses IF NOT EXISTS guards — safe to re-run

-- ── Registration session state machine ─────────────────────────────────────
CREATE TABLE IF NOT EXISTS patient_registration_sessions (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_token_hash    VARCHAR(64) NOT NULL UNIQUE,   -- SHA-256 of the raw bearer token
  user_id               UUID REFERENCES users(id) ON DELETE CASCADE,
  current_step          SMALLINT NOT NULL DEFAULT 1,   -- 1..4; 5 = complete
  email_verified        BOOLEAN NOT NULL DEFAULT FALSE,
  phone_otp_hash        VARCHAR(64),                   -- SHA-256 of 6-digit SMS OTP (step future)
  phone_verified        BOOLEAN NOT NULL DEFAULT FALSE,
  otp_attempts          SMALLINT NOT NULL DEFAULT 0,   -- brute-force guard (max 5)
  expires_at            TIMESTAMPTZ NOT NULL,
  completed_at          TIMESTAMPTZ,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_reg_sessions_token  ON patient_registration_sessions (session_token_hash);
CREATE INDEX IF NOT EXISTS idx_reg_sessions_user   ON patient_registration_sessions (user_id);
CREATE INDEX IF NOT EXISTS idx_reg_sessions_expiry ON patient_registration_sessions (expires_at);

-- Auto-update updated_at
CREATE OR REPLACE FUNCTION trg_reg_session_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;

DROP TRIGGER IF EXISTS trg_reg_session_updated_at ON patient_registration_sessions;
CREATE TRIGGER trg_reg_session_updated_at
  BEFORE UPDATE ON patient_registration_sessions
  FOR EACH ROW EXECUTE FUNCTION trg_reg_session_updated_at();

-- ── Extended user_profiles columns ─────────────────────────────────────────
-- Biological sex (distinct from gender identity already stored)
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='biological_sex'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN biological_sex VARCHAR(10)
      CHECK (biological_sex IN ('male', 'female', 'intersex', 'undisclosed'));
  END IF;
END $$;

-- National ID — stored AES-256-CBC encrypted; raw value never persisted in plaintext
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='national_id_encrypted'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN national_id_encrypted TEXT;
  END IF;
END $$;

-- Identity verification status (stub for external ID-db integration)
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='identity_verified'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN identity_verified BOOLEAN NOT NULL DEFAULT FALSE;
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='identity_verified_at'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN identity_verified_at TIMESTAMPTZ;
  END IF;
END $$;

-- Address fields
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='street_address'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN street_address VARCHAR(500);
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='governorate_or_state'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN governorate_or_state VARCHAR(100);
  END IF;
END $$;

-- Emergency contact
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='emergency_contact_name'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN emergency_contact_name VARCHAR(255);
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='emergency_contact_relationship'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN emergency_contact_relationship VARCHAR(100);
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='emergency_contact_phone'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN emergency_contact_phone VARCHAR(30);
  END IF;
END $$;

-- Clinical profile — stored as encrypted JSON text for HIPAA compliance
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='known_allergies_encrypted'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN known_allergies_encrypted TEXT;
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='current_medications_encrypted'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN current_medications_encrypted TEXT;
  END IF;
END $$;

-- chronic_conditions replaces / supplements existing chronic_diseases text column
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='chronic_conditions_encrypted'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN chronic_conditions_encrypted TEXT;
  END IF;
END $$;

-- Registration completion step watermark (1-4, NULL = legacy account)
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name='user_profiles' AND column_name='registration_step_completed'
  ) THEN
    ALTER TABLE user_profiles ADD COLUMN registration_step_completed SMALLINT DEFAULT NULL;
  END IF;
END $$;
