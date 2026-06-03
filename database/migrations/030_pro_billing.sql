-- Migration 030: Cross-provider billing tables (invoices, invoice line items)
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)

CREATE TABLE IF NOT EXISTS invoices (
  id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  provider_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  patient_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  invoice_number VARCHAR(50) UNIQUE DEFAULT ('INV-' || substr(uuid_generate_v4()::text, 1, 8)),
  status         VARCHAR(20) DEFAULT 'unpaid',
  issue_date     DATE DEFAULT CURRENT_DATE,
  due_date       DATE,
  subtotal       DECIMAL(10,2),
  tax_rate       DECIMAL(5,2) DEFAULT 0,
  tax_amount     DECIMAL(10,2) DEFAULT 0,
  total          DECIMAL(10,2),
  notes          TEXT,
  paid_at        TIMESTAMPTZ,
  created_at     TIMESTAMPTZ DEFAULT NOW(),
  updated_at     TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_invoices_provider ON invoices (provider_id, status);
CREATE INDEX IF NOT EXISTS idx_invoices_patient ON invoices (patient_id);

CREATE TABLE IF NOT EXISTS invoice_items (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  invoice_id  UUID NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  description VARCHAR(500),
  quantity    INTEGER DEFAULT 1,
  unit_price  DECIMAL(10,2),
  subtotal    DECIMAL(10,2),
  created_at  TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_invoice_items_invoice ON invoice_items (invoice_id);

CREATE OR REPLACE FUNCTION trg_pro_billing_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;

DROP TRIGGER IF EXISTS trg_invoices_updated_at ON invoices;
CREATE TRIGGER trg_invoices_updated_at BEFORE UPDATE ON invoices
  FOR EACH ROW EXECUTE FUNCTION trg_pro_billing_updated_at();
