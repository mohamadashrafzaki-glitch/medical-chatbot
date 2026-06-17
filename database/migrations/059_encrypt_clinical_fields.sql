-- Migration 059: add encrypted variants for previous_operations + transplants + chronic_diseases (clinical PII at-rest)
-- Safe to re-run.
-- NOTE: No data transform here. Encryption is app-layer (AES-256-CBC); a separate Node
--       backfill script populates these columns and the plaintext columns are retained
--       (NOT dropped) until backfill is verified. chronic_conditions_encrypted already exists
--       (separate JSON-array model for the multi-step flow); chronic_diseases_encrypted is the
--       comma-string variant and is a distinct column.
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS previous_operations_encrypted TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS transplants_encrypted TEXT;
ALTER TABLE user_profiles ADD COLUMN IF NOT EXISTS chronic_diseases_encrypted TEXT;
