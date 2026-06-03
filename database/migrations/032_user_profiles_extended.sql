-- Migration 032: add extended profile columns to user_profiles
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS chronic_diseases TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS marital_status VARCHAR(50);
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS previous_operations TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS transplants TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS organ_donor BOOLEAN DEFAULT false;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS emergency_contact_name VARCHAR(100);
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS emergency_contact_relationship VARCHAR(100);
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS emergency_contact_phone VARCHAR(20);
