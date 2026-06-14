-- Migration 055: constrain referral type values
-- Safe to re-run (idempotent guards)
--
-- referrals.type is a free-form VARCHAR(20) DEFAULT 'lab' with no enum/CHECK.
-- Multiple referrals per appointment already work (appointment_id FK is non-unique);
-- this is integrity hardening only — it pins the allowed type vocabulary so a stray
-- value cannot slip in. Drops any pre-existing constraint first so it is re-runnable.

DO $$
BEGIN
    IF to_regclass('referrals') IS NULL THEN
        RAISE NOTICE 'mig055: referrals table missing — skipped';
        RETURN;
    END IF;

    -- Drop any existing constraint of this name (idempotent re-run guard).
    IF EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'referrals_type_check'
          AND conrelid = 'referrals'::regclass
    ) THEN
        ALTER TABLE referrals DROP CONSTRAINT referrals_type_check;
    END IF;

    ALTER TABLE referrals
        ADD CONSTRAINT referrals_type_check
        CHECK (type IN ('lab', 'xray', 'mri', 'other'));
END $$;
