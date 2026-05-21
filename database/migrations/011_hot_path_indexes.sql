-- Migration 010: Hot-path performance indexes from pg_stat_statements analysis
-- Safe to re-run (uses IF NOT EXISTS guards throughout)

-- appointments(patient_id, status): patient fetches their appointments filtered by status
-- (e.g. GET /api/appointments?status=confirmed). schema.sql added this without a migration,
-- so existing DBs that initialised before that change need it applied here.
CREATE INDEX IF NOT EXISTS idx_appointments_patient_status
  ON appointments (patient_id, status);

-- appointments(doctor_id, status): doctor fetches their schedule filtered by status
-- (e.g. GET /api/appointments/doctor?status=pending). Mirrors the patient composite above.
CREATE INDEX IF NOT EXISTS idx_appointments_doctor_status
  ON appointments (doctor_id, status);

-- medical_histories(patient_id, event_date DESC): timeline query
-- ORDER BY event_date DESC WHERE patient_id = ?. Also created in migration 007 when the
-- table was first added; included here for environments that missed migration 007.
CREATE INDEX IF NOT EXISTS idx_medical_histories_patient
  ON medical_histories (patient_id, event_date DESC);
