BEGIN;

-- doctor_reviews has NO ACTION FK to appointments -- must delete first
DELETE FROM doctor_reviews;

-- appointments: cascades appointment_reminders + followup_reminders;
--               nulls prescriptions/referrals/telemedicine/insurance_claims/medical_histories
DELETE FROM appointments;
DELETE FROM appointment_waitlist;

-- referrals: nulls batch_samples + lab_orders + medical_histories referral_id
DELETE FROM referrals;
DELETE FROM batch_samples;

-- chat: cascades chat_messages + chat_summaries
DELETE FROM chat_sessions;

-- medications: cascades medication_logs + medication_schedule_rules + medication_dose_instances
DELETE FROM medications;

-- prescriptions: cascades prescription_items (appointment_id already nulled above)
DELETE FROM prescriptions;

DELETE FROM telemedicine_sessions;
DELETE FROM insurance_claims;
DELETE FROM medical_histories;

-- lab_orders: cascades lab_order_items + lab_results (which cascade lab_result_items)
DELETE FROM lab_orders;

-- refill_orders: cascades refill_order_items
DELETE FROM refill_orders;

-- reports: cascades report_medications + report_attachments
DELETE FROM reports;

DELETE FROM schedule_items;
DELETE FROM shift_schedules;
DELETE FROM notifications;
DELETE FROM audit_logs;

-- CRM: delete children before parent
DELETE FROM crm_interactions;
DELETE FROM crm_tasks;
DELETE FROM crm_pipeline_stages;
DELETE FROM crm_contacts;

DELETE FROM user_consents;
DELETE FROM login_approvals;
DELETE FROM user_sessions;
DELETE FROM password_reset_tokens;
DELETE FROM family_members;
DELETE FROM family_invitations;

COMMIT;
