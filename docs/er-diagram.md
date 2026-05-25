# MediMe ER Diagram

**Source:** `database/schema.sql` + migrations 002–017 (as of migration 017 — cookie_consents GDPR compliance)  
**Format:** [dbdiagram.io](https://dbdiagram.io) DBML — see `er-diagram.dbml`

## How to view

1. Open https://dbdiagram.io/d
2. Click **Import** → paste contents of `er-diagram.dbml`
3. The interactive diagram renders with group lanes, FK arrows, and column notes.

## Schema overview

| Group | Tables | Purpose |
|---|---|---|
| `core_users` | 10 | Identity, auth, GDPR, audit, cookie consent |
| `providers` | 10 | Doctors, hospitals, pharmacies, labs + their sub-entities |
| `hospital_relations` | 3 | M:M junction tables linking hospitals to doctors/pharmacies/labs |
| `clinical` | 9 | Appointments, prescriptions, referrals, medical history, followup reminders, reports |
| `medications_orders` | 8 | Medication tracker, refill orders, lab orders, lab results |
| `patient_features` | 8 | Family, chat (DoctorBot), schedule, notifications, subscriptions |
| `crm` | 4 | Premium CRM — unified pipeline: contacts, interactions, tasks, pipeline stages |
| `system` | 2 | Migration tracking (`schema_migrations`), pre-launch waitlist |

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
| `002_mfa.sql` | Adds `users.is_email_verified`, `mfa_enabled`, `mfa_secret_encrypted`, `mfa_preference`, `email_verification_code`, `email_verification_expires_at` |
| `003_admin_setup.sql` | Seeds superadmin account |
| `004_test_accounts.sql` | Seeds test provider accounts |
| `005_roles.sql` | Adds `users.roles TEXT[]` for multi-role support |
| `006_pending_email.sql` | Adds `users.pending_email`, `pending_email_code`, `pending_email_expires_at` |
| `007_clinical_workflow.sql` | Adds `medical_histories`, `followup_reminders`; extends `referrals` with `appointment_id`, `type`, `results_payload_url`, `results_uploaded_at`, `notes`; partial unique index `idx_appointments_no_double_book` |
| `008_ensure_clinical_tables.sql` | Idempotent guard to ensure clinical tables from 007 exist |
| `009_admin_permissions.sql` | Adds `users.admin_permissions JSONB` for sub-admin tab ACL |
| `010_schema_migrations_table.sql` | Adds `schema_migrations` tracking table |
| `011_hot_path_indexes.sql` | Adds hot-path indexes on clinical queries |
| `012_backfill_entity_staff.sql` | Backfills `entity_staff` table (now in base schema) |
| `013_backfill_password_reset_tokens.sql` | Backfills `password_reset_tokens` table (now in base schema) |
| `014_backfill_performance_indexes.sql` | Adds performance indexes across all major tables |
| `015_crm.sql` | Replaces old CRM tables (`doctor_crm_patients`, `doctor_crm_revenue`, `pharmacy_crm_sales`, `lab_crm_patients`) with unified `crm_pipeline_stages`, `crm_contacts`, `crm_interactions`, `crm_tasks`; migrates data; drops old tables |
| `016_waitlist.sql` | Adds `waitlist` table (email, subscribed_at, ip_hash, notified) with functional unique index on `LOWER(TRIM(email))` and partial index for pending notification queue |
| `017_cookie_consents.sql` | Adds `cookie_consents` table (user_id nullable, session_id, categories_accepted TEXT[], consented_at, ip_address, user_agent, policy_version, withdrawn_at) for GDPR/PECR cookie audit trail |
