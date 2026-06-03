-- Migration 026: Doctor Pro feature tables (note templates, telemedicine, waitlist, insurance claims)
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)

CREATE TABLE IF NOT EXISTS note_templates (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  doctor_id   UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
  title       VARCHAR(255) NOT NULL,
  content     TEXT,
  created_at  TIMESTAMPTZ DEFAULT NOW(),
  updated_at  TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_note_templates_doctor ON note_templates (doctor_id);

CREATE TABLE IF NOT EXISTS telemedicine_sessions (
  id                    UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  appointment_id        UUID REFERENCES appointments(id) ON DELETE SET NULL,
  doctor_id             UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
  patient_id            UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  session_url_encrypted TEXT,
  status                VARCHAR(20) DEFAULT 'scheduled',
  scheduled_at          TIMESTAMPTZ,
  duration_minutes      INTEGER,
  created_at            TIMESTAMPTZ DEFAULT NOW(),
  updated_at            TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_telemed_doctor ON telemedicine_sessions (doctor_id);
CREATE INDEX IF NOT EXISTS idx_telemed_patient ON telemedicine_sessions (patient_id);
CREATE INDEX IF NOT EXISTS idx_telemed_appointment ON telemedicine_sessions (appointment_id);

CREATE TABLE IF NOT EXISTS appointment_waitlist (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  doctor_id       UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
  patient_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  preferred_date  DATE,
  preferred_time  TIME,
  notes           TEXT,
  status          VARCHAR(20) DEFAULT 'waiting',
  notified_at     TIMESTAMPTZ,
  created_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_waitlist_doctor ON appointment_waitlist (doctor_id, status);
CREATE INDEX IF NOT EXISTS idx_waitlist_patient ON appointment_waitlist (patient_id);

CREATE TABLE IF NOT EXISTS insurance_claims (
  id                        UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  doctor_id                 UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
  patient_id                UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  appointment_id            UUID REFERENCES appointments(id) ON DELETE SET NULL,
  insurer_name              VARCHAR(255),
  claim_reference_encrypted TEXT,
  claim_amount              DECIMAL(10,2),
  status                    VARCHAR(20) DEFAULT 'submitted',
  submitted_at              TIMESTAMPTZ,
  approved_at               TIMESTAMPTZ,
  notes                     TEXT,
  created_at                TIMESTAMPTZ DEFAULT NOW(),
  updated_at                TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_claims_doctor ON insurance_claims (doctor_id, status);
CREATE INDEX IF NOT EXISTS idx_claims_patient ON insurance_claims (patient_id);

CREATE OR REPLACE FUNCTION trg_pro_doctor_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;

DROP TRIGGER IF EXISTS trg_note_templates_updated_at ON note_templates;
CREATE TRIGGER trg_note_templates_updated_at BEFORE UPDATE ON note_templates
  FOR EACH ROW EXECUTE FUNCTION trg_pro_doctor_updated_at();

DROP TRIGGER IF EXISTS trg_telemed_updated_at ON telemedicine_sessions;
CREATE TRIGGER trg_telemed_updated_at BEFORE UPDATE ON telemedicine_sessions
  FOR EACH ROW EXECUTE FUNCTION trg_pro_doctor_updated_at();

DROP TRIGGER IF EXISTS trg_insurance_claims_updated_at ON insurance_claims;
CREATE TRIGGER trg_insurance_claims_updated_at BEFORE UPDATE ON insurance_claims
  FOR EACH ROW EXECUTE FUNCTION trg_pro_doctor_updated_at();
