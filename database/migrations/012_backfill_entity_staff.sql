-- Migration 010: Backfill entity_staff table added to schema.sql without a migration
-- Safe to re-run (uses IF NOT EXISTS / DO $$ guards throughout)

CREATE TABLE IF NOT EXISTS entity_staff (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    entity_user_id  UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    staff_user_id   UUID REFERENCES users(id) ON DELETE SET NULL,
    staff_name      VARCHAR(200) NOT NULL,
    staff_email     VARCHAR(255),
    role_name       VARCHAR(100) NOT NULL,
    permissions     JSONB DEFAULT '[]',
    is_active       BOOLEAN DEFAULT true,
    notes           TEXT,
    created_by      UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_entity_staff_entity ON entity_staff(entity_user_id);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_name = 'trg_entity_staff'
      AND event_object_table = 'entity_staff'
  ) THEN
    CREATE TRIGGER trg_entity_staff
      BEFORE UPDATE ON entity_staff
      FOR EACH ROW EXECUTE FUNCTION update_updated_at();
  END IF;
END $$;
