-- Migration 037: Fix pro_lab table FK references from users(id) to labs(id) (F-155)
-- lab_report_templates, lab_equipment, qc_records, sample_batches all had
-- lab_id REFERENCES users(id) — wrong FK target. Labs are in labs.id, not users.id.

ALTER TABLE lab_report_templates
  DROP CONSTRAINT IF EXISTS lab_report_templates_lab_id_fkey;
ALTER TABLE lab_report_templates
  ADD CONSTRAINT lab_report_templates_lab_id_fkey
  FOREIGN KEY (lab_id) REFERENCES labs(id) ON DELETE CASCADE;

ALTER TABLE lab_equipment
  DROP CONSTRAINT IF EXISTS lab_equipment_lab_id_fkey;
ALTER TABLE lab_equipment
  ADD CONSTRAINT lab_equipment_lab_id_fkey
  FOREIGN KEY (lab_id) REFERENCES labs(id) ON DELETE CASCADE;

ALTER TABLE qc_records
  DROP CONSTRAINT IF EXISTS qc_records_lab_id_fkey;
ALTER TABLE qc_records
  ADD CONSTRAINT qc_records_lab_id_fkey
  FOREIGN KEY (lab_id) REFERENCES labs(id) ON DELETE CASCADE;

ALTER TABLE sample_batches
  DROP CONSTRAINT IF EXISTS sample_batches_lab_id_fkey;
ALTER TABLE sample_batches
  ADD CONSTRAINT sample_batches_lab_id_fkey
  FOREIGN KEY (lab_id) REFERENCES labs(id) ON DELETE CASCADE;
