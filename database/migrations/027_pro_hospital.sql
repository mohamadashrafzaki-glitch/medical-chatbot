-- Migration 027: Hospital Pro feature tables (beds, admissions, shifts, ORs, equipment, maintenance)
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)

CREATE TABLE IF NOT EXISTS beds (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  hospital_id   UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
  department_id UUID REFERENCES hospital_departments(id) ON DELETE SET NULL,
  ward          VARCHAR(100),
  bed_number    VARCHAR(50),
  status        VARCHAR(20) DEFAULT 'available',
  notes         TEXT,
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  updated_at    TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_beds_hospital ON beds (hospital_id, status);
CREATE INDEX IF NOT EXISTS idx_beds_department ON beds (department_id);

CREATE TABLE IF NOT EXISTS bed_admissions (
  id                    UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  bed_id                UUID NOT NULL REFERENCES beds(id) ON DELETE CASCADE,
  patient_id            UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  admitted_at           TIMESTAMPTZ,
  expected_discharge_at TIMESTAMPTZ,
  actual_discharged_at  TIMESTAMPTZ,
  diagnosis_encrypted   TEXT,
  notes                 TEXT,
  created_at            TIMESTAMPTZ DEFAULT NOW(),
  updated_at            TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_bed_admissions_bed ON bed_admissions (bed_id);
CREATE INDEX IF NOT EXISTS idx_bed_admissions_patient ON bed_admissions (patient_id);

CREATE TABLE IF NOT EXISTS shift_schedules (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  hospital_id   UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
  staff_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  department_id UUID REFERENCES hospital_departments(id) ON DELETE SET NULL,
  shift_date    DATE,
  start_time    TIME,
  end_time      TIME,
  role          VARCHAR(100),
  status        VARCHAR(20) DEFAULT 'scheduled',
  notes         TEXT,
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  updated_at    TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_shifts_hospital ON shift_schedules (hospital_id, shift_date);
CREATE INDEX IF NOT EXISTS idx_shifts_staff ON shift_schedules (staff_id, shift_date);

CREATE TABLE IF NOT EXISTS operating_rooms (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
  name        VARCHAR(255) NOT NULL,
  status      VARCHAR(20) DEFAULT 'available',
  notes       TEXT,
  created_at  TIMESTAMPTZ DEFAULT NOW(),
  updated_at  TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_operating_rooms_hospital ON operating_rooms (hospital_id);

CREATE TABLE IF NOT EXISTS or_bookings (
  id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  or_id            UUID NOT NULL REFERENCES operating_rooms(id) ON DELETE CASCADE,
  doctor_id        UUID REFERENCES doctors(id) ON DELETE SET NULL,
  patient_id       UUID REFERENCES users(id) ON DELETE SET NULL,
  scheduled_at     TIMESTAMPTZ,
  duration_minutes INTEGER,
  procedure_name   VARCHAR(255),
  status           VARCHAR(20) DEFAULT 'scheduled',
  notes            TEXT,
  created_at       TIMESTAMPTZ DEFAULT NOW(),
  updated_at       TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_or_bookings_room ON or_bookings (or_id, scheduled_at);
CREATE INDEX IF NOT EXISTS idx_or_bookings_doctor ON or_bookings (doctor_id);

CREATE TABLE IF NOT EXISTS hospital_equipment (
  id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  hospital_id         UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
  department_id       UUID REFERENCES hospital_departments(id) ON DELETE SET NULL,
  name                VARCHAR(255) NOT NULL,
  serial_number       VARCHAR(255),
  category            VARCHAR(100),
  status              VARCHAR(20) DEFAULT 'operational',
  next_maintenance_at DATE,
  notes               TEXT,
  created_at          TIMESTAMPTZ DEFAULT NOW(),
  updated_at          TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_hospital_equipment_hospital ON hospital_equipment (hospital_id, status);
CREATE INDEX IF NOT EXISTS idx_hospital_equipment_department ON hospital_equipment (department_id);

CREATE TABLE IF NOT EXISTS equipment_maintenance_logs (
  id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  equipment_id UUID NOT NULL REFERENCES hospital_equipment(id) ON DELETE CASCADE,
  performed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  performed_at TIMESTAMPTZ,
  type         VARCHAR(50),
  notes        TEXT,
  created_at   TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_equip_maint_equipment ON equipment_maintenance_logs (equipment_id, performed_at DESC);

CREATE OR REPLACE FUNCTION trg_pro_hospital_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;

DROP TRIGGER IF EXISTS trg_beds_updated_at ON beds;
CREATE TRIGGER trg_beds_updated_at BEFORE UPDATE ON beds
  FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();

DROP TRIGGER IF EXISTS trg_bed_admissions_updated_at ON bed_admissions;
CREATE TRIGGER trg_bed_admissions_updated_at BEFORE UPDATE ON bed_admissions
  FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();

DROP TRIGGER IF EXISTS trg_shift_schedules_updated_at ON shift_schedules;
CREATE TRIGGER trg_shift_schedules_updated_at BEFORE UPDATE ON shift_schedules
  FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();

DROP TRIGGER IF EXISTS trg_operating_rooms_updated_at ON operating_rooms;
CREATE TRIGGER trg_operating_rooms_updated_at BEFORE UPDATE ON operating_rooms
  FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();

DROP TRIGGER IF EXISTS trg_or_bookings_updated_at ON or_bookings;
CREATE TRIGGER trg_or_bookings_updated_at BEFORE UPDATE ON or_bookings
  FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();

DROP TRIGGER IF EXISTS trg_hospital_equipment_updated_at ON hospital_equipment;
CREATE TRIGGER trg_hospital_equipment_updated_at BEFORE UPDATE ON hospital_equipment
  FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();
