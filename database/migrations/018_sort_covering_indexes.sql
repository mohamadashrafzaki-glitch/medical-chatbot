-- Migration 018: Sort-covering indexes for hot ORDER BY queries
-- Safe to re-run (uses IF NOT EXISTS throughout)
-- See database/INDEX_AUDIT_014.md for full EXPLAIN ANALYZE analysis.

-- appointments: patient appointment list sorts by appointment_date DESC, start_time DESC
-- Query: WHERE patient_id = $1 ORDER BY appointment_date DESC, start_time DESC
-- Replaces single-column idx_appointments_patient for this query shape.
CREATE INDEX IF NOT EXISTS idx_appointments_patient_date
  ON appointments (patient_id, appointment_date DESC, start_time DESC);

-- notifications: list query sorts by created_at DESC (unread-count query is already
-- covered by idx_notifications_user_unread (user_id, is_read) from mig 014).
-- Query: WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50
CREATE INDEX IF NOT EXISTS idx_notifications_user_created
  ON notifications (user_id, created_at DESC);

-- chat_sessions: session list sorts by updated_at DESC
-- Query: WHERE patient_id = $1 ORDER BY updated_at DESC
CREATE INDEX IF NOT EXISTS idx_chat_sessions_patient_updated
  ON chat_sessions (patient_id, updated_at DESC);

-- refill_orders: pharmacy dashboard sorts by created_at DESC
-- Query: WHERE pharmacy_id = $1 ORDER BY created_at DESC
CREATE INDEX IF NOT EXISTS idx_refill_orders_pharmacy_created
  ON refill_orders (pharmacy_id, created_at DESC);
