-- 039_dynamic_med_schedule.sql
-- Dynamic, state-aware medication scheduling: lifestyle profile, dynamic rules,
-- materialized dose instances. Additive — existing medications/medication_logs untouched.
-- Idempotent (IF NOT EXISTS + guarded enums) per migration convention.

-- ── enums ────────────────────────────────────────────────────────────────
DO $$ BEGIN
  CREATE TYPE dosing_paradigm AS ENUM ('interval','lifestyle_anchored');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE dose_status AS ENUM ('pending','taken','missed','skipped','snoozed');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE lifestyle_anchor AS ENUM ('wake','breakfast','lunch','dinner','bedtime');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- ── Paradigm 2 baseline: one rhythm profile per patient ──────────────────
-- Rhythm times are health-adjacent PII → AES-256-CBC encrypted at app layer.
CREATE TABLE IF NOT EXISTS user_lifestyle_profiles (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id      UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    timezone        VARCHAR(64) NOT NULL DEFAULT 'UTC',
    wake_time_encrypted       TEXT,
    breakfast_time_encrypted  TEXT,
    lunch_time_encrypted      TEXT,
    dinner_time_encrypted     TEXT,
    bedtime_time_encrypted    TEXT,
    meal_offset_minutes       INTEGER DEFAULT 30,
    onboarded_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ── Dynamic rule attached to a medication (one rule per med) ──────────────
CREATE TABLE IF NOT EXISTS medication_schedule_rules (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    medication_id   UUID NOT NULL REFERENCES medications(id) ON DELETE CASCADE,
    patient_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    paradigm        dosing_paradigm NOT NULL,

    -- Paradigm 1: interval
    interval_minutes      INTEGER,
    drift_cap_minutes     INTEGER DEFAULT 120,
    respect_sleep_window  BOOLEAN DEFAULT true,

    -- Paradigm 2: lifestyle-anchored
    anchor_points         lifestyle_anchor[] DEFAULT '{}',
    anchor_offset_minutes INTEGER DEFAULT -30,

    -- Persistent notification engine (both paradigms)
    reminder_interval_minutes INTEGER DEFAULT 10,
    reminder_max_attempts     INTEGER DEFAULT 6,
    escalate_to_caregiver     BOOLEAN DEFAULT false,

    starts_on       DATE NOT NULL,
    ends_on         DATE,
    active          BOOLEAN DEFAULT true,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT chk_interval CHECK (paradigm <> 'interval' OR interval_minutes > 0),
    CONSTRAINT chk_anchor   CHECK (paradigm <> 'lifestyle_anchored'
                                   OR array_length(anchor_points,1) > 0)
);

CREATE INDEX IF NOT EXISTS idx_msr_med
  ON medication_schedule_rules (medication_id) WHERE active;

-- ── Materialized doses — engine source of truth ───────────────────────────
CREATE TABLE IF NOT EXISTS medication_dose_instances (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    rule_id         UUID NOT NULL REFERENCES medication_schedule_rules(id) ON DELETE CASCADE,
    medication_id   UUID NOT NULL REFERENCES medications(id) ON DELETE CASCADE,
    patient_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,

    expected_at     TIMESTAMPTZ NOT NULL,
    scheduled_at    TIMESTAMPTZ NOT NULL,
    status          dose_status NOT NULL DEFAULT 'pending',

    taken_at        TIMESTAMPTZ,
    shifted_from    TIMESTAMPTZ,
    anchor          lifestyle_anchor,

    reminder_count    INTEGER DEFAULT 0,
    next_reminder_at  TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- hot path: worker scan "what is due to ping now"
CREATE INDEX IF NOT EXISTS idx_dose_due
  ON medication_dose_instances (next_reminder_at)
  WHERE status IN ('pending','snoozed');

-- prevent duplicate materialization of the same dose
CREATE UNIQUE INDEX IF NOT EXISTS idx_dose_unique
  ON medication_dose_instances (rule_id, expected_at);

-- auto-update updated_at (reuse existing trigger fn set_updated_at if present)
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'set_updated_at') THEN
    DROP TRIGGER IF EXISTS trg_ulp_updated ON user_lifestyle_profiles;
    CREATE TRIGGER trg_ulp_updated BEFORE UPDATE ON user_lifestyle_profiles
      FOR EACH ROW EXECUTE FUNCTION set_updated_at();
    DROP TRIGGER IF EXISTS trg_msr_updated ON medication_schedule_rules;
    CREATE TRIGGER trg_msr_updated BEFORE UPDATE ON medication_schedule_rules
      FOR EACH ROW EXECUTE FUNCTION set_updated_at();
    DROP TRIGGER IF EXISTS trg_mdi_updated ON medication_dose_instances;
    CREATE TRIGGER trg_mdi_updated BEFORE UPDATE ON medication_dose_instances
      FOR EACH ROW EXECUTE FUNCTION set_updated_at();
  END IF;
END $$;
