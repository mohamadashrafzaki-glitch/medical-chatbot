-- Migration 051: patient join-now gate
-- Adds patient_joined_at to appointments (null until patient taps Join Now)
-- Adds require_join_now to user_profiles (false = doctor can view profile anytime)

ALTER TABLE appointments
  ADD COLUMN IF NOT EXISTS patient_joined_at TIMESTAMPTZ;

ALTER TABLE user_profiles
  ADD COLUMN IF NOT EXISTS require_join_now BOOLEAN NOT NULL DEFAULT true;
