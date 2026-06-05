-- Migration 011: appointment_reminders table
-- Safe to re-run (IF NOT EXISTS guards throughout)

CREATE TABLE IF NOT EXISTS appointment_reminders (
  id               UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  appointment_id   UUID        NOT NULL REFERENCES appointments(id) ON DELETE CASCADE,
  patient_id       UUID        NOT NULL REFERENCES users(id),
  remind_at        TIMESTAMPTZ NOT NULL,
  stage            VARCHAR(10) NOT NULL CHECK (stage IN ('24h', '2h', '30min')),
  sent_at          TIMESTAMPTZ,
  is_cancelled     BOOLEAN     NOT NULL DEFAULT false,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_appt_reminders_due
  ON appointment_reminders(remind_at)
  WHERE sent_at IS NULL AND is_cancelled = false;
