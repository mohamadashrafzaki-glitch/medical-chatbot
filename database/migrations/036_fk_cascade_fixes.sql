-- Migration 036: Fix missing ON DELETE rules on FK columns (F-156, F-161, F-162, F-166, F-167, F-169, F-170, F-172)

-- data_deletion_requests.user_id: SET NULL so GDPR audit trail survives user deletion (F-161)
ALTER TABLE data_deletion_requests
  DROP CONSTRAINT IF EXISTS data_deletion_requests_user_id_fkey;
ALTER TABLE data_deletion_requests
  ADD CONSTRAINT data_deletion_requests_user_id_fkey
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL;

-- lab_results.patient_id: CASCADE on patient deletion (F-162)
ALTER TABLE lab_results
  DROP CONSTRAINT IF EXISTS lab_results_patient_id_fkey;
ALTER TABLE lab_results
  ADD CONSTRAINT lab_results_patient_id_fkey
  FOREIGN KEY (patient_id) REFERENCES users(id) ON DELETE CASCADE;

-- lab_results.lab_id: CASCADE on lab deletion (F-162)
ALTER TABLE lab_results
  DROP CONSTRAINT IF EXISTS lab_results_lab_id_fkey;
ALTER TABLE lab_results
  ADD CONSTRAINT lab_results_lab_id_fkey
  FOREIGN KEY (lab_id) REFERENCES labs(id) ON DELETE CASCADE;

-- prescriptions.appointment_id: SET NULL so prescriptions survive appointment deletion (F-166)
ALTER TABLE prescriptions
  DROP CONSTRAINT IF EXISTS prescriptions_appointment_id_fkey;
ALTER TABLE prescriptions
  ADD CONSTRAINT prescriptions_appointment_id_fkey
  FOREIGN KEY (appointment_id) REFERENCES appointments(id) ON DELETE SET NULL;

-- appointments.location_id: SET NULL so appointments survive location deletion (F-167)
ALTER TABLE appointments
  DROP CONSTRAINT IF EXISTS appointments_location_id_fkey;
ALTER TABLE appointments
  ADD CONSTRAINT appointments_location_id_fkey
  FOREIGN KEY (location_id) REFERENCES doctor_locations(id) ON DELETE SET NULL;

-- chat_summaries.patient_id: CASCADE consistent with session_id cascade (F-169)
ALTER TABLE chat_summaries
  DROP CONSTRAINT IF EXISTS chat_summaries_patient_id_fkey;
ALTER TABLE chat_summaries
  ADD CONSTRAINT chat_summaries_patient_id_fkey
  FOREIGN KEY (patient_id) REFERENCES users(id) ON DELETE CASCADE;

-- report_attachments.uploaded_by: SET NULL so attachments survive uploader deletion (F-170)
ALTER TABLE report_attachments
  DROP CONSTRAINT IF EXISTS report_attachments_uploaded_by_fkey;
ALTER TABLE report_attachments
  ADD CONSTRAINT report_attachments_uploaded_by_fkey
  FOREIGN KEY (uploaded_by) REFERENCES users(id) ON DELETE SET NULL;

-- medication_logs.patient_id: CASCADE consistent with medications cascade (F-172)
ALTER TABLE medication_logs
  DROP CONSTRAINT IF EXISTS medication_logs_patient_id_fkey;
ALTER TABLE medication_logs
  ADD CONSTRAINT medication_logs_patient_id_fkey
  FOREIGN KEY (patient_id) REFERENCES users(id) ON DELETE CASCADE;
