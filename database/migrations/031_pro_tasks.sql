-- Migration 031: Staff Pro task management table
-- Safe to re-run (all statements use IF NOT EXISTS guards)

CREATE TABLE IF NOT EXISTS pro_tasks (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  assigned_by UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  assigned_to UUID REFERENCES users(id) ON DELETE SET NULL,
  title       VARCHAR(255) NOT NULL,
  description TEXT,
  priority    VARCHAR(20) DEFAULT 'medium',
  status      VARCHAR(20) DEFAULT 'open',
  due_date    DATE,
  created_at  TIMESTAMPTZ DEFAULT NOW(),
  updated_at  TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_pro_tasks_assigned_to ON pro_tasks (assigned_to, status);
CREATE INDEX IF NOT EXISTS idx_pro_tasks_assigned_by ON pro_tasks (assigned_by);

CREATE OR REPLACE FUNCTION trg_pro_tasks_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_pro_tasks_updated_at ON pro_tasks;
CREATE TRIGGER trg_pro_tasks_updated_at
  BEFORE UPDATE ON pro_tasks
  FOR EACH ROW EXECUTE FUNCTION trg_pro_tasks_updated_at();
