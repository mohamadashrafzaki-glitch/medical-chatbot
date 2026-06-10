-- Migration 046: link lab_orders back to their originating referral
-- lab_orders created by complete-visit / refer-lab had no FK to referrals,
-- so retargeting a referral's destination could not atomically update the
-- matching lab order. referral_id lets both rows be updated in one
-- transaction; ON DELETE SET NULL keeps walk-in orders unaffected.
-- Safe to re-run

ALTER TABLE lab_orders ADD COLUMN IF NOT EXISTS referral_id UUID REFERENCES referrals(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_lab_orders_referral ON lab_orders (referral_id);
