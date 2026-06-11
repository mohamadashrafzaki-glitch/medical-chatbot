-- Migration 054: add doctor_notes column to chat_summaries
-- Stores a clinical HPI-style intake note for the treating doctor,
-- distinct from the patient-facing summary fields.
ALTER TABLE chat_summaries
  ADD COLUMN IF NOT EXISTS doctor_notes TEXT;
