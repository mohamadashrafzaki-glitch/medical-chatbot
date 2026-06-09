-- 042: add missing schedule_times column to medications (schema drift fix).
-- chat.routes.js fetchContext SELECTs schedule_times for DoctorBot triage context;
-- prod medications table predated the column → "column does not exist" (42703),
-- silently dropping patient medication context from triage. Idempotent.
ALTER TABLE medications ADD COLUMN IF NOT EXISTS schedule_times TEXT[] DEFAULT '{}';
