-- Migration 015: Pro CRM unified schema
-- Creates crm_pipeline_stages, crm_contacts, crm_interactions, crm_tasks
-- Seeds pipeline stages for all 4 roles
-- Migrates doctor_crm_patients, lab_crm_patients, pharmacy_crm_sales to crm_contacts
-- Migrates doctor_crm_revenue, pharmacy_crm_sales revenue to crm_interactions
-- Drops old tables

BEGIN;

-- 1. PIPELINE STAGES
CREATE TABLE IF NOT EXISTS crm_pipeline_stages (
  id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  role         user_role NOT NULL,
  stage_key    TEXT NOT NULL,
  label        TEXT NOT NULL,
  position     INT NOT NULL,
  color        TEXT NOT NULL DEFAULT '#64748b',
  is_terminal  BOOLEAN NOT NULL DEFAULT false,
  UNIQUE(role, stage_key)
);

-- 2. CONTACTS
CREATE TABLE IF NOT EXISTS crm_contacts (
  id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  owner_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  owner_role       user_role NOT NULL,
  pipeline_stage   TEXT NOT NULL,
  full_name        TEXT NOT NULL,
  phone            TEXT,
  email            TEXT,
  app_user_id      UUID REFERENCES users(id) ON DELETE SET NULL,
  tags             TEXT[] NOT NULL DEFAULT '{}',
  notes            TEXT,
  source           TEXT NOT NULL DEFAULT 'manual' CHECK (source IN ('manual','csv_import','app_link')),
  stage_updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at       TIMESTAMPTZ,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. INTERACTIONS
CREATE TABLE IF NOT EXISTS crm_interactions (
  id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  contact_id UUID NOT NULL REFERENCES crm_contacts(id) ON DELETE CASCADE,
  type       TEXT NOT NULL CHECK (type IN ('call','message','visit','note','revenue')),
  metadata   JSONB NOT NULL DEFAULT '{}',
  notes      TEXT,
  -- NULL when the logging user has been deleted
  logged_by  UUID REFERENCES users(id) ON DELETE SET NULL,
  logged_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. TASKS
CREATE TABLE IF NOT EXISTS crm_tasks (
  id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  contact_id   UUID NOT NULL REFERENCES crm_contacts(id) ON DELETE CASCADE,
  owner_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title        TEXT NOT NULL,
  due_at       TIMESTAMPTZ,
  priority     TEXT NOT NULL DEFAULT 'medium' CHECK (priority IN ('low','medium','high')),
  done         BOOLEAN NOT NULL DEFAULT false,
  auto_created BOOLEAN NOT NULL DEFAULT false,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. INDEXES
CREATE INDEX IF NOT EXISTS idx_crm_contacts_owner      ON crm_contacts(owner_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_crm_contacts_app_user   ON crm_contacts(app_user_id) WHERE app_user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_crm_contacts_stage      ON crm_contacts(pipeline_stage, owner_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_crm_tasks_owner         ON crm_tasks(owner_id, done, due_at);
CREATE INDEX IF NOT EXISTS idx_crm_interactions_contact ON crm_interactions(contact_id);
CREATE INDEX IF NOT EXISTS idx_crm_tasks_contact        ON crm_tasks(contact_id);

-- 6. SEED PIPELINE STAGES
INSERT INTO crm_pipeline_stages (role, stage_key, label, position, color, is_terminal) VALUES
  -- Doctor
  ('doctor', 'new_patient',    'New Patient',     1, '#3b82f6', false),
  ('doctor', 'first_visit',    '1st Visit Done',  2, '#f59e0b', false),
  ('doctor', 'ongoing_care',   'Ongoing Care',    3, '#8b5cf6', false),
  ('doctor', 'needs_followup', 'Needs Follow-up', 4, '#ef4444', false),
  ('doctor', 'stable',         'Stable',          5, '#10b981', true),
  -- Hospital
  ('hospital', 'inquiry',      'Inquiry',         1, '#3b82f6', false),
  ('hospital', 'assessment',   'Assessment',      2, '#f59e0b', false),
  ('hospital', 'admitted',     'Admitted',        3, '#8b5cf6', false),
  ('hospital', 'in_treatment', 'In Treatment',    4, '#ec4899', false),
  ('hospital', 'discharged',   'Discharged',      5, '#14b8a6', false),
  ('hospital', 'followup',     'Follow-up',       6, '#10b981', true),
  -- Lab
  ('lab', 'referral_in',      'Referral In',      1, '#3b82f6', false),
  ('lab', 'awaiting_sample',  'Awaiting Sample',  2, '#f59e0b', false),
  ('lab', 'processing',       'Processing',       3, '#8b5cf6', false),
  ('lab', 'results_ready',    'Results Ready',    4, '#ec4899', false),
  ('lab', 'delivered',        'Delivered',        5, '#10b981', true),
  -- Pharmacy
  ('pharmacy', 'new_rx',      'New Rx',           1, '#3b82f6', false),
  ('pharmacy', 'active_rx',   'Active Rx',        2, '#8b5cf6', false),
  ('pharmacy', 'refill_due',  'Refill Due',       3, '#f59e0b', false),
  ('pharmacy', 'refilled',    'Refilled',         4, '#14b8a6', false),
  ('pharmacy', 'lapsed',      'Lapsed',           5, '#ef4444', false),
  ('pharmacy', 're_engaged',  'Re-engaged',       6, '#10b981', true)
ON CONFLICT (role, stage_key) DO NOTHING;

-- 7. MIGRATE EXISTING DATA (safe -- all INSERT ... SELECT with IF EXISTS guards)
DO $$
BEGIN
  -- doctor_crm_patients -> crm_contacts
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'doctor_crm_patients') THEN
    INSERT INTO crm_contacts (owner_id, owner_role, pipeline_stage, full_name, phone, email, app_user_id, notes, source, created_at)
    SELECT
      doctor_id,
      'doctor',
      COALESCE(pipeline_stage, 'new_patient'),
      COALESCE(full_name, name, 'Unknown'),
      phone,
      email,
      app_user_id,
      notes,
      'manual',
      COALESCE(created_at, NOW())
    FROM doctor_crm_patients;
  END IF;

  -- lab_crm_patients -> crm_contacts
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'lab_crm_patients') THEN
    INSERT INTO crm_contacts (owner_id, owner_role, pipeline_stage, full_name, phone, email, source, created_at)
    SELECT
      lab_id,
      'lab',
      COALESCE(pipeline_stage, 'referral_in'),
      COALESCE(full_name, name, 'Unknown'),
      phone,
      email,
      'manual',
      COALESCE(created_at, NOW())
    FROM lab_crm_patients;
  END IF;

  -- pharmacy_crm_sales -> crm_contacts
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'pharmacy_crm_sales') THEN
    INSERT INTO crm_contacts (owner_id, owner_role, pipeline_stage, full_name, phone, email, source, created_at)
    SELECT
      pharmacy_id,
      'pharmacy',
      COALESCE(pipeline_stage, 'new_rx'),
      COALESCE(full_name, customer_name, 'Unknown'),
      phone,
      email,
      'manual',
      COALESCE(created_at, NOW())
    FROM pharmacy_crm_sales;

    -- pharmacy_crm_sales revenue -> crm_interactions
    -- NOTE: Revenue rows have no direct contact FK. Each row is linked to the owner's
    -- oldest contact to avoid fan-out duplication. Rows with no contact are skipped.
    INSERT INTO crm_interactions (contact_id, type, metadata, notes, logged_by, logged_at)
    SELECT
      (SELECT id FROM crm_contacts
       WHERE owner_id = s.pharmacy_id AND owner_role = 'pharmacy'
       ORDER BY created_at ASC LIMIT 1),
      'revenue',
      jsonb_build_object('amount', s.total_amount, 'currency', COALESCE(s.currency, 'USD')),
      s.notes,
      s.pharmacy_id,
      COALESCE(s.sale_date, s.created_at, NOW())
    FROM pharmacy_crm_sales s
    WHERE s.total_amount IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM crm_contacts
        WHERE owner_id = s.pharmacy_id AND owner_role = 'pharmacy'
      );
  END IF;

  -- doctor_crm_revenue -> crm_interactions
  -- NOTE: Revenue rows have no direct contact FK. Each row is linked to the owner's
  -- oldest contact to avoid fan-out duplication. Rows with no contact are skipped.
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'doctor_crm_revenue') THEN
    INSERT INTO crm_interactions (contact_id, type, metadata, notes, logged_by, logged_at)
    SELECT
      (SELECT id FROM crm_contacts
       WHERE owner_id = r.doctor_id AND owner_role = 'doctor'
       ORDER BY created_at ASC LIMIT 1),
      'revenue',
      jsonb_build_object('amount', r.amount, 'currency', COALESCE(r.currency, 'USD')),
      r.notes,
      r.doctor_id,
      COALESCE(r.created_at, NOW())
    FROM doctor_crm_revenue r
    WHERE r.amount IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM crm_contacts
        WHERE owner_id = r.doctor_id AND owner_role = 'doctor'
      );
  END IF;
END $$;

-- 8. DROP OLD TABLES
DROP TABLE IF EXISTS doctor_crm_patients;
DROP TABLE IF EXISTS doctor_crm_revenue;
DROP TABLE IF EXISTS lab_crm_patients;
DROP TABLE IF EXISTS pharmacy_crm_sales;

COMMIT;
