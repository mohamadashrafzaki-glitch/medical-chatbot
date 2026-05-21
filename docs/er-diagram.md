# MediMe ER Diagram

**Source:** `database/schema.sql` + migrations 007 (clinical workflow), 009 (admin permissions)  
**Format:** [dbdiagram.io](https://dbdiagram.io) DBML — see `er-diagram.dbml`

## How to view

1. Open https://dbdiagram.io/d
2. Click **Import** → paste contents of `er-diagram.dbml`
3. The interactive diagram renders with group lanes, FK arrows, and column notes.

## Schema overview

| Group | Tables | Purpose |
|---|---|---|
| `core_users` | 9 | Identity, auth, GDPR, audit |
| `providers` | 10 | Doctors, hospitals, pharmacies, labs + their sub-entities |
| `hospital_relations` | 3 | M:M junction tables linking hospitals to doctors/pharmacies/labs |
| `clinical` | 9 | Appointments, prescriptions, referrals, medical history, followup reminders, reports |
| `medications_orders` | 8 | Medication tracker, refill orders, lab orders, lab results |
| `patient_features` | 8 | Family, chat (DoctorBot), schedule, notifications, subscriptions |
| `crm` | 4 | Premium CRM — doctor revenue, pharmacy sales, lab patients |

## Key cross-cutting joins

```
users ──(1:1)── doctors / hospitals / pharmacies / labs
                   │
appointments ◄─── doctors.id + users.id (patient)
     │
     ├── prescriptions ──► prescription_items
     ├── referrals ──► labs (to_lab_id)
     ├── medical_histories   (immutable event log)
     └── followup_reminders  (push scheduler)

lab_orders ──► lab_results ──► lab_result_items
referrals.results_payload_url → Cloudflare R2 (encrypted file)

hospital_doctors / hospital_pharmacies / hospital_labs
  → M:M binding of hospital to each provider type

entity_staff.entity_user_id → users (any provider owner)
entity_staff.staff_user_id  → users (staff app account, nullable)
```

## Conventions

- All PKs: `UUID DEFAULT uuid_generate_v4()`
- All timestamps: `TIMESTAMPTZ` (never naive `TIMESTAMP`)
- `*_encrypted` columns: AES-256-CBC ciphertext applied at app layer (`backend/utils/crypto.js`). Never use in `WHERE` — equality won't match ciphertext.
- `updated_at` auto-bumped by trigger `update_updated_at()` on all mutable tables.
- `ON DELETE CASCADE` — child rows die with parent (e.g. `user_profiles`, `appointments`).
- `ON DELETE SET NULL` — FK nulled, row retained for audit/history (e.g. `referrals.to_lab_id`, `medical_histories.appointment_id`).

## Migrations applied beyond base schema

| Migration | Change |
|---|---|
| `007_clinical_workflow.sql` | Adds `medical_histories`, `followup_reminders`; extends `referrals` with `appointment_id`, `type`, `results_payload_url`, etc.; partial unique index `idx_appointments_no_double_book` |
| `009_admin_permissions.sql` | Adds `users.admin_permissions JSONB` for sub-admin tab ACL |
