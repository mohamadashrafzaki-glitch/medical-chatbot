-- Migration 012: Backfill performance indexes added to schema.sql without a migration
-- Safe to re-run (uses IF NOT EXISTS throughout)

-- insurance_info: patient booking
CREATE INDEX IF NOT EXISTS idx_insurance_user ON insurance_info(user_id);

-- family_members
CREATE INDEX IF NOT EXISTS idx_family_members_primary ON family_members(primary_user_id);
CREATE INDEX IF NOT EXISTS idx_family_members_member  ON family_members(member_user_id);

-- family_invitations
CREATE INDEX IF NOT EXISTS idx_family_inv_inviter ON family_invitations(inviter_id);
CREATE INDEX IF NOT EXISTS idx_family_inv_contact ON family_invitations(invitee_contact);
CREATE INDEX IF NOT EXISTS idx_family_inv_token   ON family_invitations(token);

-- prescriptions
CREATE INDEX IF NOT EXISTS idx_prescriptions_patient ON prescriptions(patient_id);
CREATE INDEX IF NOT EXISTS idx_prescriptions_doctor  ON prescriptions(doctor_id);

-- prescription_items
CREATE INDEX IF NOT EXISTS idx_prescription_items_rx ON prescription_items(prescription_id);

-- chat sessions and summaries
CREATE INDEX IF NOT EXISTS idx_chat_sessions_patient  ON chat_sessions(patient_id);
CREATE INDEX IF NOT EXISTS idx_chat_summaries_patient ON chat_summaries(patient_id);

-- refill orders and items
CREATE INDEX IF NOT EXISTS idx_refill_orders_pharmacy    ON refill_orders(pharmacy_id);
CREATE INDEX IF NOT EXISTS idx_refill_order_items_order  ON refill_order_items(order_id);

-- pharmacy inventory and CRM
CREATE INDEX IF NOT EXISTS idx_pharmacy_inventory_pharmacy ON pharmacy_inventory(pharmacy_id);
CREATE INDEX IF NOT EXISTS idx_pharmacy_crm_sales_pharmacy ON pharmacy_crm_sales(pharmacy_id);

-- lab tests, order items, result items, CRM
CREATE INDEX IF NOT EXISTS idx_lab_tests_lab           ON lab_tests(lab_id);
CREATE INDEX IF NOT EXISTS idx_lab_order_items_order   ON lab_order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_lab_result_items_result ON lab_result_items(result_id);
CREATE INDEX IF NOT EXISTS idx_lab_crm_patients_lab    ON lab_crm_patients(lab_id);

-- reports
CREATE INDEX IF NOT EXISTS idx_reports_doctor             ON reports(doctor_id);
CREATE INDEX IF NOT EXISTS idx_report_medications_report  ON report_medications(report_id);
CREATE INDEX IF NOT EXISTS idx_report_attachments_report  ON report_attachments(report_id);

-- medication logs
CREATE INDEX IF NOT EXISTS idx_medication_logs_med ON medication_logs(medication_id);

-- doctor locations and availability
CREATE INDEX IF NOT EXISTS idx_doctor_locations_doctor    ON doctor_locations(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_availability_doctor ON doctor_availability(doctor_id);

-- appointments composite indexes
CREATE INDEX IF NOT EXISTS idx_appointments_patient_status ON appointments(patient_id, status);
CREATE INDEX IF NOT EXISTS idx_appointments_status         ON appointments(status);

-- notifications unread count composite
CREATE INDEX IF NOT EXISTS idx_notifications_user_unread ON notifications(user_id, is_read);

-- doctor CRM
CREATE INDEX IF NOT EXISTS idx_doctor_crm_patients_doctor ON doctor_crm_patients(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_crm_revenue_doctor  ON doctor_crm_revenue(doctor_id);
