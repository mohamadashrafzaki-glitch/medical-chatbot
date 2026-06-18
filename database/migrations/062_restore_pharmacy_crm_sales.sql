-- 062_restore_pharmacy_crm_sales.sql
-- The deployed pharmacy.routes.js /sales (GET+POST) and the pharmacy dashboard
-- Sales-CRM tab query `pharmacy_crm_sales`, but migration 015 (CRM consolidation)
-- dropped it while the route/dashboard were never migrated to the unified CRM —
-- leaving /pharmacy/sales returning 500 on every pharmacy dashboard load, which
-- triggers the global connection-error overlay and blocks the whole dashboard.
-- Restore the table to match the deployed code. Idempotent.

CREATE TABLE IF NOT EXISTS pharmacy_crm_sales (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  pharmacy_id   UUID NOT NULL REFERENCES pharmacies(id) ON DELETE CASCADE,
  customer_name VARCHAR(200),
  items         JSONB DEFAULT '[]'::jsonb,
  total         DECIMAL(12,2) DEFAULT 0,
  payment_type  VARCHAR(50),
  sale_date     TIMESTAMPTZ DEFAULT NOW(),
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_pharmacy_crm_sales_pharmacy ON pharmacy_crm_sales(pharmacy_id);
