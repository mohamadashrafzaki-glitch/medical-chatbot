# FK ON DELETE Behavior Audit

Schema: `database/schema.sql` + migrations 007–008  
Audited: 2026-05-22

---

## Decision Framework

Three behaviors appear in this schema:

| Behavior | When used | Effect |
|---|---|---|
| `CASCADE` | Child is meaningless without parent | Parent delete removes all children |
| `SET NULL` | Child has independent value; FK is attribution, not ownership | Parent delete nullifies the FK column |
| *(no clause)* | Implicit `RESTRICT` / `NO ACTION` | Parent delete **blocked** if child rows exist |

---

## Full FK Inventory

### users as parent

| Child table.column | ON DELETE | Rationale |
|---|---|---|
| `user_profiles.user_id` | CASCADE | Profile is a 1-to-1 extension of the account; no account = no profile |
| `insurance_info.user_id` | CASCADE | Personal data owned by account; GDPR right-to-erasure wipes with account |
| `payment_methods.user_id` | CASCADE | Payment tokens are account-scoped; retain would leave orphaned billing data |
| `doctors.user_id` | CASCADE | Doctor entity is an extension of the user account |
| `hospitals.user_id` | CASCADE | Hospital entity is an extension of the user account |
| `pharmacies.user_id` | CASCADE | Pharmacy entity is an extension of the user account |
| `labs.user_id` | CASCADE | Lab entity is an extension of the user account |
| `appointments.patient_id` | CASCADE | Appointment record only has value in the context of the patient |
| `prescriptions.patient_id` | CASCADE | Prescription travels with the patient's account |
| `medications.patient_id` | CASCADE | Medication schedule is patient-owned |
| `refill_orders.patient_id` | CASCADE | Order history belongs to patient |
| `family_members.primary_user_id` | CASCADE | Family links are owned by the primary account |
| `family_invitations.inviter_id` | CASCADE | Pending invites are meaningless once inviter account is gone |
| `reports.patient_id` | CASCADE | Report record belongs to patient |
| `chat_sessions.patient_id` | CASCADE | Chat history is patient-owned; DoctorBot sessions have no clinical permanence |
| `schedule_items.patient_id` | CASCADE | Personal schedule is patient-owned |
| `notifications.user_id` | CASCADE | Notification inbox is account-scoped |
| `subscriptions.user_id` | CASCADE | Subscription billing tied to account; financial audit is in payment processor |
| `user_consents.user_id` | CASCADE | GDPR consent log travels with account (deletion itself is the consent action) |
| `password_reset_tokens.user_id` | CASCADE | Tokens are account-scoped session artifacts |
| `entity_staff.entity_user_id` | CASCADE | Staff list owned by the entity operator account |
| `medical_histories.patient_id` | CASCADE | Clinical event log is patient-owned; GDPR deletion removes it |
| `followup_reminders.patient_id` | CASCADE | Push-trigger row has no value after patient account deleted |
| `doctor_crm_patients.app_user_id` | SET NULL | CRM entry retains offline name/phone data even after app account closed; `app_user_id` is optional attribution |
| `lab_crm_patients.app_user_id` | SET NULL | Same pattern: CRM record survives, link to app account nullified |
| `entity_staff.staff_user_id` | SET NULL | Staff record (name/email/role) is preserved for historical org chart; app account link is optional |
| `entity_staff.created_by` | SET NULL | Creation attribution is informational; record survives |
| `family_members.member_user_id` | *(RESTRICT)* | **See inconsistency note #1 below** |
| `referrals.patient_id` | *(RESTRICT)* | **See inconsistency note #2 below** |
| `medication_logs.patient_id` | *(RESTRICT)* | Effectively safe in practice (cascade chain via medications clears rows first) but implicit |
| `chat_summaries.patient_id` | *(RESTRICT)* | Effectively safe (cascade chain via chat_sessions clears rows first) but implicit |
| `lab_results.patient_id` | *(RESTRICT)* | Effectively safe (cascade chain via lab_orders clears rows first) but implicit |
| `data_deletion_requests.user_id` | *(RESTRICT)* | Intentional: deletion request must be processed before account can be purged |
| `audit_logs.user_id` | *(RESTRICT / nullable)* | Audit trail must not vanish when user is deleted; log is a regulatory record |

---

### doctors as parent

| Child table.column | ON DELETE | Rationale |
|---|---|---|
| `doctor_locations.doctor_id` | CASCADE | Location is sub-entity of doctor; no doctor = no location |
| `doctor_availability.doctor_id` | CASCADE | Availability slots owned by doctor |
| `hospital_doctors.doctor_id` | CASCADE | Association row dissolves when either side is deleted |
| `doctor_crm_patients.doctor_id` | CASCADE | CRM data is owned by that doctor |
| `doctor_crm_revenue.doctor_id` | CASCADE | Revenue entries owned by doctor |
| `hospital_departments.head_doctor_id` | SET NULL | Department persists after head doctor leaves; vacancy is a valid org state |
| `appointments.doctor_id` | CASCADE | Appointment record is tied to doctor identity |
| `prescriptions.doctor_id` | *(RESTRICT)* | **See inconsistency note #3 below** |
| `referrals.from_doctor_id` | *(RESTRICT)* | **See inconsistency note #2 below** |
| `referrals.to_doctor_id` | *(RESTRICT)* | **See inconsistency note #2 below** |
| `lab_orders.referring_doctor_id` | *(RESTRICT / nullable)* | Nullable so only blocks if non-null; should be SET NULL |
| `reports.doctor_id` | *(RESTRICT / nullable)* | Nullable so only blocks if non-null; should be SET NULL |

---

### hospitals as parent

| Child table.column | ON DELETE | Rationale |
|---|---|---|
| `hospital_departments.hospital_id` | CASCADE | Department is sub-entity of hospital |
| `hospital_doctors.hospital_id` | CASCADE | Association dissolves when hospital deleted |
| `hospital_pharmacies.hospital_id` | CASCADE | Same |
| `hospital_labs.hospital_id` | CASCADE | Same |

---

### pharmacies as parent

| Child table.column | ON DELETE | Rationale |
|---|---|---|
| `pharmacy_inventory.pharmacy_id` | CASCADE | Inventory owned by pharmacy |
| `hospital_pharmacies.pharmacy_id` | CASCADE | Association dissolves when pharmacy deleted |
| `pharmacy_crm_sales.pharmacy_id` | CASCADE | Sales records owned by pharmacy |
| `refill_orders.pharmacy_id` | *(RESTRICT)* | **See inconsistency note #4 below** |

---

### labs as parent

| Child table.column | ON DELETE | Rationale |
|---|---|---|
| `lab_tests.lab_id` | CASCADE | Tests owned by lab |
| `lab_crm_patients.lab_id` | CASCADE | CRM data owned by lab |
| `hospital_labs.lab_id` | CASCADE | Association dissolves when lab deleted |
| `referrals.to_lab_id` | SET NULL | Referral audit trail preserved; lab destination nullified if lab closed |
| `lab_orders.lab_id` | *(RESTRICT)* | **See inconsistency note #4 below** |
| `lab_results.lab_id` | *(RESTRICT)* | Results are clinical records; lab deletion blocked until results are archived |

---

### appointments as parent

| Child table.column | ON DELETE | Rationale |
|---|---|---|
| `medical_histories.appointment_id` | SET NULL | Clinical event persists in patient history even after appointment record is purged; appointment link is attribution |
| `followup_reminders.appointment_id` | CASCADE | Reminder has no meaning if appointment is deleted |
| `prescriptions.appointment_id` | *(RESTRICT / nullable)* | Prescription survives appointment; nullable so only blocks if set |

---

### clinical tables (migrations 007/008)

| Child table.column | ON DELETE | Rationale |
|---|---|---|
| `medical_histories.appointment_id` | SET NULL | Retain clinical event log; nullify appointment link — history outlives scheduling records |
| `medical_histories.referral_id` | SET NULL | Retain clinical event log; nullify referral link — history outlives the referral workflow row |
| `followup_reminders.patient_id` | CASCADE | Reminder row is patient-scoped; no patient = no reminder |
| `followup_reminders.appointment_id` | CASCADE | Reminder tied directly to appointment; transient push trigger, safe to cascade |

---

## Inconsistencies & Risks

### #1 — `family_members.member_user_id` implicit RESTRICT
**Risk:** Deleting a family member's user account fails if they appear as `member_user_id` in another user's family list.  
**Fix:** SET NULL — the family_members record should survive the account deletion with `member_user_id` nullified. Primary user can re-link or remove the entry.

### #2 — `referrals` has no ON DELETE on `from_doctor_id`, `to_doctor_id`, `patient_id`
**Risk:** Cannot delete a patient who has referrals even though `appointments.patient_id` cascades. The cascade chain does not reach `referrals` — referrals are independent rows, not children of appointments. A patient deletion is blocked by this FK.  
Similarly, a doctor with issued or received referrals cannot be deleted.  
**Fix:** All three columns should be SET NULL. A referral is an audit/workflow record; it should outlive the individual actors.

### #3 — `prescriptions.doctor_id` implicit RESTRICT
**Risk:** Cannot delete a doctor who has ever written a prescription, even after they leave the platform.  
**Fix:** SET NULL — prescription remains for the patient's clinical history; doctor attribution becomes null.

### #4 — `refill_orders.pharmacy_id` and `lab_orders.lab_id` implicit RESTRICT
**Risk:** Cannot delete a pharmacy or lab entity if any orders reference them (including completed/cancelled ones).  
**Fix:** SET NULL — the order is a patient financial/clinical record that should survive provider deregistration, with provider link nullified.

### #5 — `report_attachments.uploaded_by` implicit RESTRICT (nullable)
**Risk:** If `uploaded_by` is non-null and that user is deleted, the deletion is blocked.  
**Fix:** SET NULL — attachment survives; uploader attribution becomes null.

---

## Pattern Summary

**CASCADE = ownership.** The child row has no semantic existence without its parent. A `user_profiles` row without a `users` row is undefined. A `prescription_items` row without a `prescriptions` row is an orphaned line item with no clinical context. Deleting the parent is the correct signal to destroy the subtree.

**SET NULL = attribution.** The child row has independent clinical, financial, or operational value beyond the lifetime of the referenced entity. `medical_histories.appointment_id` is SET NULL because the clinical event is permanent while the appointment record is transient scheduling data. `referrals.to_lab_id` is SET NULL because the referral workflow log outlives the lab's registration. `hospital_departments.head_doctor_id` is SET NULL because a vacant head position is a valid org state.

**Implicit RESTRICT = accidental.** None of the implicit RESTRICT cases in this schema are documented as intentional design choices (except `data_deletion_requests.user_id` and `audit_logs.user_id`, which are deliberate). All others are missing ON DELETE clauses that will surface as runtime errors when accounts or providers are deprovisioned.
