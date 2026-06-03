-- Migration 028: Pharmacy Pro enhanced inventory (suppliers, purchase orders, batch lots, reorder alerts)
-- Safe to re-run (uses IF NOT EXISTS / IF EXISTS guards throughout)

CREATE TABLE IF NOT EXISTS suppliers (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  pharmacy_id     UUID NOT NULL REFERENCES pharmacies(id) ON DELETE CASCADE,
  name            VARCHAR(255) NOT NULL,
  contact_name    VARCHAR(255),
  email_encrypted TEXT,
  phone_encrypted TEXT,
  address         TEXT,
  notes           TEXT,
  is_active       BOOLEAN DEFAULT TRUE,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_suppliers_pharmacy ON suppliers (pharmacy_id, is_active);

CREATE TABLE IF NOT EXISTS purchase_orders (
  id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  pharmacy_id       UUID NOT NULL REFERENCES pharmacies(id) ON DELETE CASCADE,
  supplier_id       UUID REFERENCES suppliers(id) ON DELETE SET NULL,
  reference_number  VARCHAR(100) UNIQUE,
  status            VARCHAR(20) DEFAULT 'pending',
  total_amount      DECIMAL(10,2),
  expected_delivery DATE,
  received_at       TIMESTAMPTZ,
  notes             TEXT,
  created_at        TIMESTAMPTZ DEFAULT NOW(),
  updated_at        TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_purchase_orders_pharmacy ON purchase_orders (pharmacy_id, status);
CREATE INDEX IF NOT EXISTS idx_purchase_orders_supplier ON purchase_orders (supplier_id);

CREATE TABLE IF NOT EXISTS purchase_order_items (
  id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  po_id             UUID NOT NULL REFERENCES purchase_orders(id) ON DELETE CASCADE,
  medication_name   VARCHAR(255) NOT NULL,
  dosage            VARCHAR(100),
  quantity_ordered  INTEGER,
  quantity_received INTEGER DEFAULT 0,
  unit_price        DECIMAL(10,2),
  created_at        TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_po_items_po ON purchase_order_items (po_id);

CREATE TABLE IF NOT EXISTS medication_batch_lots (
  id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  pharmacy_id       UUID NOT NULL REFERENCES pharmacies(id) ON DELETE CASCADE,
  inventory_item_id UUID REFERENCES pharmacy_inventory(id) ON DELETE SET NULL,
  lot_number        VARCHAR(100),
  batch_number      VARCHAR(100),
  expiry_date       DATE,
  quantity          INTEGER,
  received_at       TIMESTAMPTZ,
  notes             TEXT,
  created_at        TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_batch_lots_pharmacy ON medication_batch_lots (pharmacy_id);
CREATE INDEX IF NOT EXISTS idx_batch_lots_inventory ON medication_batch_lots (inventory_item_id);
CREATE INDEX IF NOT EXISTS idx_batch_lots_expiry ON medication_batch_lots (expiry_date);

CREATE TABLE IF NOT EXISTS pharmacy_reorder_alerts (
  id                 UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  pharmacy_id        UUID NOT NULL REFERENCES pharmacies(id) ON DELETE CASCADE,
  inventory_item_id  UUID REFERENCES pharmacy_inventory(id) ON DELETE CASCADE,
  threshold_quantity INTEGER,
  is_active          BOOLEAN DEFAULT TRUE,
  last_alerted_at    TIMESTAMPTZ,
  created_at         TIMESTAMPTZ DEFAULT NOW(),
  updated_at         TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_reorder_alerts_pharmacy ON pharmacy_reorder_alerts (pharmacy_id, is_active);
CREATE INDEX IF NOT EXISTS idx_reorder_alerts_inventory ON pharmacy_reorder_alerts (inventory_item_id);

CREATE OR REPLACE FUNCTION trg_pro_pharmacy_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;

DROP TRIGGER IF EXISTS trg_suppliers_updated_at ON suppliers;
CREATE TRIGGER trg_suppliers_updated_at BEFORE UPDATE ON suppliers
  FOR EACH ROW EXECUTE FUNCTION trg_pro_pharmacy_updated_at();

DROP TRIGGER IF EXISTS trg_purchase_orders_updated_at ON purchase_orders;
CREATE TRIGGER trg_purchase_orders_updated_at BEFORE UPDATE ON purchase_orders
  FOR EACH ROW EXECUTE FUNCTION trg_pro_pharmacy_updated_at();

DROP TRIGGER IF EXISTS trg_reorder_alerts_updated_at ON pharmacy_reorder_alerts;
CREATE TRIGGER trg_reorder_alerts_updated_at BEFORE UPDATE ON pharmacy_reorder_alerts
  FOR EACH ROW EXECUTE FUNCTION trg_pro_pharmacy_updated_at();
