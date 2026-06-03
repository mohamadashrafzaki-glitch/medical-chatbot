-- Migration 029: Lab Pro feature tables (report templates, equipment, calibration, QC, sample batches)
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)

CREATE TABLE IF NOT EXISTS lab_report_templates (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  lab_id        UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  test_name     VARCHAR(255) NOT NULL,
  description   TEXT,
  fields_schema JSONB,
  header_notes  TEXT,
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  updated_at    TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_lab_report_templates_lab ON lab_report_templates (lab_id);

CREATE TABLE IF NOT EXISTS lab_equipment (
  id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  lab_id              UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name                VARCHAR(255) NOT NULL,
  serial_number       VARCHAR(255),
  category            VARCHAR(100),
  last_calibrated_at  TIMESTAMPTZ,
  next_calibration_at TIMESTAMPTZ,
  status              VARCHAR(20) DEFAULT 'active',
  notes               TEXT,
  created_at          TIMESTAMPTZ DEFAULT NOW(),
  updated_at          TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_lab_equipment_lab ON lab_equipment (lab_id, status);

CREATE TABLE IF NOT EXISTS calibration_logs (
  id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  equipment_id UUID NOT NULL REFERENCES lab_equipment(id) ON DELETE CASCADE,
  performed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  performed_at TIMESTAMPTZ,
  result       VARCHAR(100),
  pass         BOOLEAN,
  notes        TEXT,
  created_at   TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_calibration_logs_equipment ON calibration_logs (equipment_id, performed_at DESC);

CREATE TABLE IF NOT EXISTS qc_records (
  id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  lab_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  test_name      VARCHAR(255) NOT NULL,
  control_lot    VARCHAR(100),
  target_value   DECIMAL,
  actual_value   DECIMAL,
  acceptable_min DECIMAL,
  acceptable_max DECIMAL,
  pass           BOOLEAN,
  performed_at   TIMESTAMPTZ,
  analyst_id     UUID REFERENCES users(id) ON DELETE SET NULL,
  notes          TEXT,
  created_at     TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_qc_records_lab ON qc_records (lab_id, performed_at DESC);

CREATE TABLE IF NOT EXISTS sample_batches (
  id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  lab_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  batch_code   VARCHAR(100) UNIQUE,
  status       VARCHAR(20) DEFAULT 'open',
  created_at   TIMESTAMPTZ DEFAULT NOW(),
  completed_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_sample_batches_lab ON sample_batches (lab_id, status);

CREATE TABLE IF NOT EXISTS batch_samples (
  id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  batch_id     UUID NOT NULL REFERENCES sample_batches(id) ON DELETE CASCADE,
  referral_id  UUID REFERENCES referrals(id) ON DELETE SET NULL,
  sample_code  VARCHAR(100),
  status       VARCHAR(20) DEFAULT 'pending',
  collected_at TIMESTAMPTZ,
  processed_at TIMESTAMPTZ,
  notes        TEXT,
  created_at   TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_batch_samples_batch ON batch_samples (batch_id);
CREATE INDEX IF NOT EXISTS idx_batch_samples_referral ON batch_samples (referral_id);

CREATE OR REPLACE FUNCTION trg_pro_lab_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;

DROP TRIGGER IF EXISTS trg_lab_report_templates_updated_at ON lab_report_templates;
CREATE TRIGGER trg_lab_report_templates_updated_at BEFORE UPDATE ON lab_report_templates
  FOR EACH ROW EXECUTE FUNCTION trg_pro_lab_updated_at();

DROP TRIGGER IF EXISTS trg_lab_equipment_updated_at ON lab_equipment;
CREATE TRIGGER trg_lab_equipment_updated_at BEFORE UPDATE ON lab_equipment
  FOR EACH ROW EXECUTE FUNCTION trg_pro_lab_updated_at();
