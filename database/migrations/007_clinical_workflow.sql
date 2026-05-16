-- Migration 007: Clinical workflow — double-booking prevention, referral extensions, medical history
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)

-- ── 1. Double-booking prevention ────────────────────────────────────────────
-- Partial unique index: two active appointments for the same doctor+date+time are impossible.
-- Cancelled and no-show slots are excluded so they can be rebooked.
CREATE UNIQUE INDEX IF NOT EXISTS idx_appointments_no_double_book
  ON appointments (doctor_id, appointment_date, start_time)
  WHERE status NOT IN ('cancelled', 'no_show');

-- ── 2. Referrals table extensions ───────────────────────────────────────────
ALTER TABLE referrals
  ADD COLUMN IF NOT EXISTS appointment_id       UUID REFERENCES appointments(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS type                 VARCHAR(20) DEFAULT 'lab',
  ADD COLUMN IF NOT EXISTS results_payload_url  TEXT,
  ADD COLUMN IF NOT EXISTS results_uploaded_at  TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS notes                TEXT;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.table_constraints
    WHERE constraint_name = 'fk_referrals_to_lab' AND table_name = 'referrals'
  ) THEN
    ALTER TABLE referrals
      ADD CONSTRAINT fk_referrals_to_lab FOREIGN KEY (to_lab_id) REFERENCES labs(id) ON DELETE SET NULL;
  END IF;
END $$;

-- ── 3. Medical histories ─────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS medical_histories (
  id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  patient_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  event_type     VARCHAR(30) NOT NULL,
  event_date     DATE NOT NULL,
  appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL,
  referral_id    UUID REFERENCES referrals(id) ON DELETE SET NULL,
  doctor_name    VARCHAR(200),
  diagnosis      TEXT,
  notes          TEXT,
  document_url   TEXT,
  created_at     TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_medical_histories_patient
  ON medical_histories (patient_id, event_date DESC);

-- ── 4. Followup reminders (7-day push scheduler) ─────────────────────────────
CREATE TABLE IF NOT EXISTS followup_reminders (
  id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  patient_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  appointment_id UUID REFERENCES appointments(id) ON DELETE CASCADE,
  fire_at        TIMESTAMPTZ NOT NULL,
  fired          BOOLEAN DEFAULT false,
  created_at     TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_followup_reminders_pending
  ON followup_reminders (fire_at) WHERE fired = false;
