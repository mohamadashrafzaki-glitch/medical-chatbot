-- Migration 052: FK ON DELETE SET NULL fixes (audit-trail preservation) + missing updated_at triggers
-- Idempotent: safe to re-run.
--
-- Part A: FKs that currently RESTRICT (no ON DELETE rule) or CASCADE-destroy clinical
-- records are switched to ON DELETE SET NULL so records survive user/entity deletion.
-- Columns that were NOT NULL are made nullable first (approved approach).
-- Note: 036 set lab_results.patient_id/lab_id to CASCADE — superseded here by SET NULL.
--
-- Part B: BEFORE UPDATE updated_at triggers for refill_orders, pharmacy_inventory,
-- family_members, chat_sessions (all have updated_at columns but no trigger).

-- ============================================================================
-- Part A: FK ON DELETE SET NULL
-- ============================================================================
-- Helper: drops whatever FK constraint currently exists on (table, column)
-- (actual name discovered from catalogs — may differ from canonical *_fkey),
-- then re-adds it with ON DELETE SET NULL. Optionally drops NOT NULL first.
-- Skips silently if the table is missing or the FK is already SET NULL.
CREATE OR REPLACE FUNCTION _mig052_fk_set_null(
    p_table         text,
    p_column        text,
    p_ref_table     text,
    p_ref_column    text,
    p_drop_not_null boolean
) RETURNS void AS $fn$
DECLARE
    v_con      record;
    v_done     boolean := false;
BEGIN
    IF to_regclass(p_table) IS NULL OR to_regclass(p_ref_table) IS NULL THEN
        RAISE NOTICE 'mig052: table % or % missing — skipped', p_table, p_ref_table;
        RETURN;
    END IF;

    IF p_drop_not_null THEN
        EXECUTE format('ALTER TABLE %I ALTER COLUMN %I DROP NOT NULL', p_table, p_column);
    END IF;

    -- Find every FK constraint on this exact single column; keep one that is
    -- already ON DELETE SET NULL (confdeltype = 'n'), drop any other.
    FOR v_con IN
        SELECT con.conname, con.confdeltype
        FROM pg_constraint con
        JOIN pg_class rel  ON rel.oid = con.conrelid
        JOIN pg_attribute att ON att.attrelid = rel.oid
                             AND att.attnum = con.conkey[1]
        WHERE con.contype = 'f'
          AND rel.relname = p_table
          AND array_length(con.conkey, 1) = 1
          AND att.attname = p_column
    LOOP
        IF v_con.confdeltype = 'n' THEN
            v_done := true; -- already correct
        ELSE
            EXECUTE format('ALTER TABLE %I DROP CONSTRAINT %I', p_table, v_con.conname);
        END IF;
    END LOOP;

    IF NOT v_done THEN
        EXECUTE format(
            'ALTER TABLE %I ADD CONSTRAINT %I FOREIGN KEY (%I) REFERENCES %I(%I) ON DELETE SET NULL',
            p_table, p_table || '_' || p_column || '_fkey',
            p_column, p_ref_table, p_ref_column
        );
    END IF;
END;
$fn$ LANGUAGE plpgsql;

DO $$
BEGIN
    -- referrals: preserve referral audit trail when doctor/patient deleted
    PERFORM _mig052_fk_set_null('referrals',      'from_doctor_id', 'doctors',    'id', true);
    PERFORM _mig052_fk_set_null('referrals',      'to_doctor_id',   'doctors',    'id', false);
    PERFORM _mig052_fk_set_null('referrals',      'patient_id',     'users',      'id', true);
    -- lab_results: clinical results must survive patient/lab deletion (supersedes 036 CASCADE)
    PERFORM _mig052_fk_set_null('lab_results',    'patient_id',     'users',      'id', true);
    PERFORM _mig052_fk_set_null('lab_results',    'lab_id',         'labs',       'id', true);
    -- family_members: keep family record when linked member account deleted
    PERFORM _mig052_fk_set_null('family_members', 'member_user_id', 'users',      'id', false);
    -- prescriptions: keep prescription history when doctor deleted
    PERFORM _mig052_fk_set_null('prescriptions',  'doctor_id',      'doctors',    'id', true);
    -- refill_orders: keep order history when pharmacy deleted
    PERFORM _mig052_fk_set_null('refill_orders',  'pharmacy_id',    'pharmacies', 'id', true);
    -- lab_orders: keep order history when lab deleted
    PERFORM _mig052_fk_set_null('lab_orders',     'lab_id',         'labs',       'id', true);
END $$;

DROP FUNCTION IF EXISTS _mig052_fk_set_null(text, text, text, text, boolean);

-- ============================================================================
-- Part B: missing updated_at triggers (function update_updated_at() from schema.sql)
-- ============================================================================
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'update_updated_at') THEN
        RAISE NOTICE 'mig052: update_updated_at() missing — triggers skipped';
        RETURN;
    END IF;

    IF to_regclass('refill_orders') IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_refill_orders' AND tgrelid = 'refill_orders'::regclass
    ) THEN
        CREATE TRIGGER trg_refill_orders BEFORE UPDATE ON refill_orders
            FOR EACH ROW EXECUTE FUNCTION update_updated_at();
    END IF;

    IF to_regclass('pharmacy_inventory') IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_pharmacy_inventory' AND tgrelid = 'pharmacy_inventory'::regclass
    ) THEN
        CREATE TRIGGER trg_pharmacy_inventory BEFORE UPDATE ON pharmacy_inventory
            FOR EACH ROW EXECUTE FUNCTION update_updated_at();
    END IF;

    IF to_regclass('family_members') IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_family_members' AND tgrelid = 'family_members'::regclass
    ) THEN
        CREATE TRIGGER trg_family_members BEFORE UPDATE ON family_members
            FOR EACH ROW EXECUTE FUNCTION update_updated_at();
    END IF;

    IF to_regclass('chat_sessions') IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_chat_sessions' AND tgrelid = 'chat_sessions'::regclass
    ) THEN
        CREATE TRIGGER trg_chat_sessions BEFORE UPDATE ON chat_sessions
            FOR EACH ROW EXECUTE FUNCTION update_updated_at();
    END IF;
END $$;
