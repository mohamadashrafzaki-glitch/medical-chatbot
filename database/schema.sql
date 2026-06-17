-- MediMe Database Schema - PostgreSQL 15+ (16+ required for IS JSON OBJECT check)
-- ============================================================================
-- NOTE: snapshot reference only — fresh installs should still prefer applying
-- database/migrations/ sequentially. This file is synced through migration 052
-- (final column/FK/index/trigger state after all ALTERs applied). Seed-only
-- migrations (003, 004, 040, 044, 045, 050) are not reflected here.
-- ============================================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TYPE user_role AS ENUM ('patient','doctor','hospital','pharmacy','lab','staff','admin');
CREATE TYPE appointment_status AS ENUM ('pending','confirmed','completed','cancelled','no_show');
CREATE TYPE order_status AS ENUM ('pending','confirmed','processing','ready','shipped','delivered','cancelled');
CREATE TYPE notification_type AS ENUM ('alert','appointment','medication','update','invitation','system');
CREATE TYPE subscription_tier AS ENUM ('basic','premium');
CREATE TYPE schedule_item_type AS ENUM ('medication','appointment','reminder','test');
CREATE TYPE invitation_status AS ENUM ('pending','accepted','declined','expired');
CREATE TYPE chat_role AS ENUM ('user','assistant','system');
CREATE TYPE verification_status AS ENUM ('pending','verified','rejected');
-- Dynamic medication scheduling enums (migration 039)
CREATE TYPE dosing_paradigm AS ENUM ('interval','lifestyle_anchored');
CREATE TYPE dose_status AS ENUM ('pending','taken','missed','skipped','snoozed');
CREATE TYPE lifestyle_anchor AS ENUM ('wake','breakfast','lunch','dinner','bedtime');

-- USERS
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role user_role NOT NULL DEFAULT 'patient',
    is_active BOOLEAN DEFAULT true,
    preferred_language VARCHAR(5) DEFAULT 'en',
    last_login_at TIMESTAMPTZ,
    failed_login_attempts INTEGER DEFAULT 0,
    locked_until TIMESTAMPTZ,
    refresh_token_hash VARCHAR(255),
    fcm_token TEXT,
    -- Email verification & MFA (migration 002)
    is_email_verified BOOLEAN NOT NULL DEFAULT FALSE,
    mfa_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    mfa_secret_encrypted TEXT,
    mfa_preference VARCHAR(20) NOT NULL DEFAULT 'none',
    email_verification_code VARCHAR(6),
    email_verification_expires_at TIMESTAMPTZ,
    -- Multi-role support (migration 005)
    roles TEXT[] DEFAULT '{}',
    -- Pending email change (migrations 006, 038)
    pending_email TEXT,
    pending_email_code VARCHAR(6),
    pending_email_expires_at TIMESTAMPTZ,
    pending_email_attempts SMALLINT NOT NULL DEFAULT 0,
    -- Sub-admin access control (migrations 009, 018 — IS JSON OBJECT needs PG 16+)
    admin_permissions JSONB DEFAULT '{}',
    -- Super admin flag (migration 035)
    is_super_admin BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT check_admin_permissions_is_object CHECK (admin_permissions IS JSON OBJECT)
);

CREATE TABLE user_profiles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID UNIQUE NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    date_of_birth DATE,
    gender VARCHAR(10),
    blood_type VARCHAR(5),
    avatar_url TEXT,
    city VARCHAR(100),
    country VARCHAR(100),
    allergies_encrypted TEXT,
    chronic_diseases TEXT,
    marital_status VARCHAR(50),
    previous_operations TEXT,
    transplants TEXT,
    organ_donor BOOLEAN DEFAULT false,
    emergency_contact_name VARCHAR(100),
    emergency_contact_relationship VARCHAR(100),
    emergency_contact_phone VARCHAR(20),
    -- Patient registration extensions (migration 025)
    biological_sex VARCHAR(10) CHECK (biological_sex IN ('male', 'female', 'intersex', 'undisclosed')),
    national_id_encrypted TEXT,
    identity_verified BOOLEAN NOT NULL DEFAULT FALSE,
    identity_verified_at TIMESTAMPTZ,
    street_address VARCHAR(500),
    governorate_or_state VARCHAR(100),
    known_allergies_encrypted TEXT,
    current_medications_encrypted TEXT,
    chronic_conditions_encrypted TEXT,
    -- Encrypted clinical PII at-rest (migration 059); plaintext previous_operations/transplants/chronic_diseases retained until backfill verified
    previous_operations_encrypted TEXT,
    transplants_encrypted TEXT,
    chronic_diseases_encrypted TEXT,
    registration_step_completed SMALLINT DEFAULT NULL,
    -- National ID last-4 + type (migration 049)
    national_id_last4 VARCHAR(4),
    id_type VARCHAR(20) CHECK (id_type IN ('national_id', 'ssn')),
    -- Join-now gate (migration 051)
    require_join_now BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE insurance_info (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider VARCHAR(255) NOT NULL,
    member_id VARCHAR(100) NOT NULL,
    coverage_percentage DECIMAL(5,2) DEFAULT 0,
    is_primary BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE payment_methods (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    card_type VARCHAR(20),
    last_four VARCHAR(4) NOT NULL,
    is_default BOOLEAN DEFAULT false,
    token_encrypted TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- DOCTORS
CREATE TABLE doctors (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID UNIQUE NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    specialization VARCHAR(100) NOT NULL,
    bio TEXT,
    license_number VARCHAR(100) NOT NULL,
    license_verified verification_status DEFAULT 'pending',
    license_expires_at TIMESTAMPTZ,
    education TEXT,
    fellowship TEXT,
    experience_years INTEGER DEFAULT 0,
    consultation_price DECIMAL(10,2) DEFAULT 0,
    currency VARCHAR(3) DEFAULT 'USD',
    is_available_today BOOLEAN DEFAULT false,
    rating DECIMAL(3,2) DEFAULT 0,
    review_count INT NOT NULL DEFAULT 0,
    subscription_tier subscription_tier DEFAULT 'basic',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE doctor_locations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    facility_name VARCHAR(255) NOT NULL,
    facility_type VARCHAR(50),
    city VARCHAR(100),
    country VARCHAR(100),
    area VARCHAR(100),
    is_primary BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE doctor_availability (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    day_of_week INTEGER NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    slot_duration_minutes INTEGER DEFAULT 30,
    is_active BOOLEAN DEFAULT true
);

-- HOSPITALS
CREATE TABLE hospitals (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID UNIQUE NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    license_number VARCHAR(100) NOT NULL,
    license_verified verification_status DEFAULT 'pending',
    license_expires_at TIMESTAMPTZ,
    address TEXT, city VARCHAR(100), country VARCHAR(100),
    phone VARCHAR(20), description TEXT,
    subscription_tier subscription_tier DEFAULT 'basic',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE hospital_departments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    head_doctor_id UUID REFERENCES doctors(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- PHARMACIES
CREATE TABLE pharmacies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID UNIQUE NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    license_number VARCHAR(100) NOT NULL,
    license_verified verification_status DEFAULT 'pending',
    license_expires_at TIMESTAMPTZ,
    address TEXT, city VARCHAR(100), country VARCHAR(100),
    phone VARCHAR(20),
    delivery_available BOOLEAN DEFAULT true,
    delivery_fee DECIMAL(10,2) DEFAULT 0,
    delivery_time VARCHAR(100),
    subscription_tier subscription_tier DEFAULT 'basic',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE pharmacy_inventory (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    pharmacy_id UUID NOT NULL REFERENCES pharmacies(id) ON DELETE CASCADE,
    medication_name VARCHAR(255) NOT NULL,
    dosage VARCHAR(100),
    quantity_in_stock INTEGER DEFAULT 0,
    unit_price DECIMAL(10,2) DEFAULT 0,
    reorder_level INTEGER DEFAULT 10,
    expiry_date DATE,
    batch_number_encrypted TEXT,
    supplier_notes_encrypted TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- APPOINTMENTS
-- patient_id/doctor_id nullable + ON DELETE SET NULL (migration 048) so records
-- survive user/doctor deletion for audit trail.
CREATE TABLE appointments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID REFERENCES users(id) ON DELETE SET NULL,
    doctor_id UUID REFERENCES doctors(id) ON DELETE SET NULL,
    location_id UUID REFERENCES doctor_locations(id) ON DELETE SET NULL,
    appointment_date DATE NOT NULL,
    start_time TIME NOT NULL,
    status appointment_status DEFAULT 'pending',
    appointment_type VARCHAR(100),
    notes TEXT,
    consultation_fee DECIMAL(10,2),
    total_due DECIMAL(10,2),
    confirmation_id VARCHAR(20),
    chat_session_id UUID, -- FK added after chat_sessions below (migration 047)
    patient_joined_at TIMESTAMPTZ, -- join-now gate (migration 051)
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- PRESCRIPTIONS
CREATE TABLE prescriptions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL,
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID REFERENCES doctors(id) ON DELETE SET NULL,
    diagnosis TEXT, symptoms TEXT, notes TEXT,
    is_active BOOLEAN DEFAULT true,
    prescribed_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE prescription_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    prescription_id UUID NOT NULL REFERENCES prescriptions(id) ON DELETE CASCADE,
    medication_name VARCHAR(255) NOT NULL,
    dosage VARCHAR(100), frequency VARCHAR(100),
    duration VARCHAR(100), instructions TEXT
);

-- from_doctor_id/patient_id nullable + ON DELETE SET NULL (migration 052) so the
-- referral audit trail survives doctor/patient deletion.
CREATE TABLE referrals (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    from_doctor_id UUID REFERENCES doctors(id) ON DELETE SET NULL,
    to_doctor_id UUID REFERENCES doctors(id) ON DELETE SET NULL,
    to_lab_id UUID,
    patient_id UUID REFERENCES users(id) ON DELETE SET NULL,
    reason TEXT NOT NULL, urgency VARCHAR(20) DEFAULT 'normal',
    status VARCHAR(20) DEFAULT 'pending',
    -- Clinical workflow extensions (migration 007)
    appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL,
    type VARCHAR(20) DEFAULT 'lab',
    results_payload_url TEXT,
    results_uploaded_at TIMESTAMPTZ,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- referrals.type allowed vocabulary (migration 055) — integrity hardening,
-- multi-referral per appointment already works (appointment_id FK is non-unique).
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'referrals_type_check'
          AND conrelid = 'referrals'::regclass
    ) THEN
        ALTER TABLE referrals
            ADD CONSTRAINT referrals_type_check
            CHECK (type IN ('lab', 'xray', 'mri', 'other'));
    END IF;
END $$;

-- MEDICATIONS
CREATE TABLE medications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    dosage VARCHAR(100), frequency VARCHAR(100),
    schedule_times TEXT[] DEFAULT '{}',
    prescribing_doctor VARCHAR(255),
    next_dose_time TIMESTAMPTZ,
    stock_doses INTEGER DEFAULT 0,
    total_doses INTEGER DEFAULT 0,
    is_taken BOOLEAN DEFAULT false,
    color_class VARCHAR(50) DEFAULT 'text-cyan-700',
    bg_class VARCHAR(50) DEFAULT 'bg-cyan-100',
    price DECIMAL(10,2) DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE medication_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    medication_id UUID NOT NULL REFERENCES medications(id) ON DELETE CASCADE,
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    taken_at TIMESTAMPTZ DEFAULT NOW(),
    was_taken BOOLEAN DEFAULT true
);

-- REFILL ORDERS
-- pharmacy_id nullable + ON DELETE SET NULL (migration 052) — order history survives pharmacy deletion.
CREATE TABLE refill_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    pharmacy_id UUID REFERENCES pharmacies(id) ON DELETE SET NULL,
    order_number VARCHAR(20) UNIQUE NOT NULL,
    status order_status DEFAULT 'pending',
    subtotal DECIMAL(10,2) DEFAULT 0,
    delivery_fee DECIMAL(10,2) DEFAULT 0,
    total DECIMAL(10,2) DEFAULT 0,
    delivery_address TEXT, delivery_time VARCHAR(100),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE refill_order_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID NOT NULL REFERENCES refill_orders(id) ON DELETE CASCADE,
    medication_name VARCHAR(255) NOT NULL,
    dosage VARCHAR(100),
    quantity INTEGER DEFAULT 1,
    unit_price DECIMAL(10,2) DEFAULT 0
);

-- FAMILY
CREATE TABLE family_members (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    primary_user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    member_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    name VARCHAR(255) NOT NULL,
    relationship VARCHAR(50) NOT NULL,
    date_of_birth DATE, blood_type VARCHAR(5),
    primary_doctor VARCHAR(255), avatar_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE family_invitations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    inviter_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    invitee_contact VARCHAR(255),
    relationship VARCHAR(50),
    status invitation_status DEFAULT 'pending',
    token VARCHAR(255) UNIQUE NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- REPORTS
CREATE TABLE reports (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID REFERENCES doctors(id),
    title VARCHAR(255) NOT NULL,
    report_date DATE NOT NULL,
    doctor_name VARCHAR(255), location VARCHAR(255),
    symptoms TEXT, diagnosis TEXT,
    color_class VARCHAR(50) DEFAULT 'bg-purple-100',
    text_color_class VARCHAR(50) DEFAULT 'text-purple-800',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE report_medications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    report_id UUID NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
    medication_info TEXT NOT NULL
);

CREATE TABLE report_attachments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    report_id UUID NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
    file_name VARCHAR(255) NOT NULL,
    file_type VARCHAR(50),
    file_url TEXT,
    encryption_key_id VARCHAR(100),
    uploaded_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- CHAT (DoctorBot)
CREATE TABLE chat_sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(255),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE chat_messages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    session_id UUID NOT NULL REFERENCES chat_sessions(id) ON DELETE CASCADE,
    role chat_role NOT NULL,
    content TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE chat_summaries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    session_id UUID NOT NULL REFERENCES chat_sessions(id) ON DELETE CASCADE,
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(255),
    symptoms TEXT, recommendations TEXT, alert_message TEXT,
    generated_at TIMESTAMPTZ DEFAULT NOW()
);

-- SCHEDULE
CREATE TABLE schedule_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    item_date DATE NOT NULL, item_time TIME NOT NULL,
    item_type schedule_item_type NOT NULL,
    title VARCHAR(255) NOT NULL, detail TEXT,
    notes TEXT, instructions TEXT,
    location VARCHAR(255), doctor_name VARCHAR(255),
    facility VARCHAR(255), department VARCHAR(255),
    is_completed BOOLEAN DEFAULT false,
    icon_name VARCHAR(50) DEFAULT 'Calendar',
    color_class VARCHAR(50), text_color_class VARCHAR(50),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- NOTIFICATIONS
CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type notification_type NOT NULL,
    title VARCHAR(255), message TEXT NOT NULL,
    icon_name VARCHAR(50), color_class VARCHAR(50), bg_class VARCHAR(50),
    is_read BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- SUBSCRIPTIONS
CREATE TABLE subscriptions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    tier subscription_tier NOT NULL DEFAULT 'basic',
    started_at TIMESTAMPTZ DEFAULT NOW(),
    expires_at TIMESTAMPTZ,
    is_active BOOLEAN DEFAULT true,
    features JSONB DEFAULT '{}',
    monthly_price DECIMAL(10,2) DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- CRM TABLES (Premium tier, unified — migration 015 replaced the legacy
-- doctor_crm_patients / doctor_crm_revenue / lab_crm_patients / pharmacy_crm_sales tables)
CREATE TABLE crm_pipeline_stages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    role user_role NOT NULL,
    stage_key TEXT NOT NULL,
    label TEXT NOT NULL,
    position INT NOT NULL,
    color TEXT NOT NULL DEFAULT '#64748b',
    is_terminal BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(role, stage_key)
);

CREATE TABLE crm_contacts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    owner_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    owner_role user_role NOT NULL,
    pipeline_stage TEXT NOT NULL,
    full_name TEXT NOT NULL,
    phone TEXT,
    email TEXT,
    app_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    tags TEXT[] NOT NULL DEFAULT '{}',
    notes TEXT,
    source TEXT NOT NULL DEFAULT 'manual' CHECK (source IN ('manual','csv_import','app_link')),
    stage_updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE crm_interactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    contact_id UUID NOT NULL REFERENCES crm_contacts(id) ON DELETE CASCADE,
    type TEXT NOT NULL CHECK (type IN ('call','message','visit','note','revenue')),
    metadata JSONB NOT NULL DEFAULT '{}',
    notes TEXT,
    logged_by UUID REFERENCES users(id) ON DELETE SET NULL,
    logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE crm_tasks (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    contact_id UUID NOT NULL REFERENCES crm_contacts(id) ON DELETE CASCADE,
    owner_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    due_at TIMESTAMPTZ,
    priority TEXT NOT NULL DEFAULT 'medium' CHECK (priority IN ('low','medium','high')),
    done BOOLEAN NOT NULL DEFAULT false,
    auto_created BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_crm_contacts_owner ON crm_contacts(owner_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_crm_contacts_app_user ON crm_contacts(app_user_id) WHERE app_user_id IS NOT NULL;
CREATE INDEX idx_crm_contacts_stage ON crm_contacts(pipeline_stage, owner_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_crm_tasks_owner ON crm_tasks(owner_id, done, due_at);
CREATE INDEX idx_crm_interactions_contact ON crm_interactions(contact_id);
CREATE INDEX idx_crm_tasks_contact ON crm_tasks(contact_id);

-- LABS
CREATE TYPE lab_order_status AS ENUM ('pending','sample_collected','processing','results_ready','delivered','cancelled');
CREATE TYPE lab_order_source AS ENUM ('doctor_referral','walk_in');

CREATE TABLE labs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID UNIQUE NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    license_number VARCHAR(100) NOT NULL,
    license_verified verification_status DEFAULT 'pending',
    license_expires_at TIMESTAMPTZ,
    address TEXT, city VARCHAR(100), country VARCHAR(100),
    phone VARCHAR(20), description TEXT,
    available_services TEXT[] DEFAULT '{}',
    subscription_tier subscription_tier DEFAULT 'basic',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE lab_tests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    lab_id UUID NOT NULL REFERENCES labs(id) ON DELETE CASCADE,
    test_name VARCHAR(255) NOT NULL,
    test_code VARCHAR(50),
    description TEXT,
    price DECIMAL(10,2) DEFAULT 0,
    turnaround_hours INTEGER DEFAULT 24,
    is_available BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- lab_id nullable + ON DELETE SET NULL (migration 052) — order history survives lab deletion.
CREATE TABLE lab_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    lab_id UUID REFERENCES labs(id) ON DELETE SET NULL,
    referring_doctor_id UUID REFERENCES doctors(id),
    referral_id UUID REFERENCES referrals(id) ON DELETE SET NULL,
    order_number VARCHAR(20) UNIQUE NOT NULL,
    source lab_order_source DEFAULT 'walk_in',
    status lab_order_status DEFAULT 'pending',
    notes TEXT,
    scheduled_date DATE,
    scheduled_time TIME,
    total DECIMAL(10,2) DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE lab_order_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID NOT NULL REFERENCES lab_orders(id) ON DELETE CASCADE,
    test_name VARCHAR(255) NOT NULL,
    test_code VARCHAR(50),
    unit_price DECIMAL(10,2) DEFAULT 0
);

-- patient_id/lab_id nullable + ON DELETE SET NULL (migration 052, supersedes 036 CASCADE)
-- — clinical results survive patient/lab deletion.
CREATE TABLE lab_results (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID NOT NULL REFERENCES lab_orders(id) ON DELETE CASCADE,
    patient_id UUID REFERENCES users(id) ON DELETE SET NULL,
    lab_id UUID REFERENCES labs(id) ON DELETE SET NULL,
    result_date DATE NOT NULL,
    notes TEXT,
    file_url TEXT,
    encryption_key_id VARCHAR(100),
    iv TEXT,
    is_released BOOLEAN DEFAULT false,
    released_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE lab_result_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    result_id UUID NOT NULL REFERENCES lab_results(id) ON DELETE CASCADE,
    test_name VARCHAR(255) NOT NULL,
    value TEXT,
    unit VARCHAR(50),
    reference_range VARCHAR(100),
    flag VARCHAR(20) DEFAULT 'normal'
);

-- HOSPITAL SUB-ENTITY ASSIGNMENTS
CREATE TABLE hospital_doctors (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    assigned_at TIMESTAMPTZ DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true,
    UNIQUE(hospital_id, doctor_id)
);

CREATE TABLE hospital_pharmacies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    pharmacy_id UUID NOT NULL REFERENCES pharmacies(id) ON DELETE CASCADE,
    assigned_at TIMESTAMPTZ DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true,
    UNIQUE(hospital_id, pharmacy_id)
);

CREATE TABLE hospital_labs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    lab_id UUID NOT NULL REFERENCES labs(id) ON DELETE CASCADE,
    assigned_at TIMESTAMPTZ DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true,
    UNIQUE(hospital_id, lab_id)
);

-- GDPR COMPLIANCE
CREATE TABLE user_consents (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    consent_type VARCHAR(100) NOT NULL,
    granted BOOLEAN NOT NULL,
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- user_id FK is ON DELETE SET NULL (migration 036) so the GDPR audit trail
-- survives user deletion. NOTE: 036 changed only the FK rule — the column's
-- original NOT NULL was never dropped by any migration.
CREATE TABLE data_deletion_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE SET NULL, -- nullable since 053 (SET NULL target)
    requested_at TIMESTAMPTZ DEFAULT NOW(),
    completed_at TIMESTAMPTZ,
    status VARCHAR(20) DEFAULT 'pending',
    requested_by_ip INET,
    -- Explicit wipe schedule (migration 024)
    scheduled_wipe_at TIMESTAMPTZ DEFAULT NOW() + INTERVAL '30 days'
);

-- AUDIT LOGS
CREATE TABLE audit_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id),
    action VARCHAR(100) NOT NULL,
    resource_type VARCHAR(100), resource_id UUID,
    details JSONB, ip_address INET,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- INDEXES
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_role ON users(role);
CREATE INDEX idx_appointments_patient ON appointments(patient_id);
CREATE INDEX idx_appointments_doctor ON appointments(doctor_id);
CREATE INDEX idx_appointments_date ON appointments(appointment_date);
-- Double-booking guard (from migration 007): one active appointment per doctor/date/time
CREATE UNIQUE INDEX idx_appointments_no_double_book
    ON appointments (doctor_id, appointment_date, start_time)
    WHERE status NOT IN ('cancelled', 'no_show');
CREATE INDEX idx_medications_patient ON medications(patient_id);
CREATE INDEX idx_refill_orders_patient ON refill_orders(patient_id);
CREATE INDEX idx_reports_patient ON reports(patient_id);
CREATE INDEX idx_chat_messages_session ON chat_messages(session_id);
CREATE INDEX idx_schedule_items_patient ON schedule_items(patient_id, item_date);
CREATE INDEX idx_notifications_user ON notifications(user_id);
CREATE INDEX idx_audit_logs_user ON audit_logs(user_id);
CREATE INDEX idx_doctors_spec ON doctors(specialization);
-- Hot-path composite (migration 011_hot_path_indexes)
CREATE INDEX idx_appointments_doctor_status ON appointments(doctor_id, status);
-- Sort-covering indexes (migration 023)
CREATE INDEX idx_appointments_patient_date ON appointments(patient_id, appointment_date DESC, start_time DESC);
CREATE INDEX idx_notifications_user_created ON notifications(user_id, created_at DESC);
CREATE INDEX idx_chat_sessions_patient_updated ON chat_sessions(patient_id, updated_at DESC);
CREATE INDEX idx_refill_orders_pharmacy_created ON refill_orders(pharmacy_id, created_at DESC);
-- Retention purge range scan (migration 020)
CREATE INDEX idx_audit_logs_created_at ON audit_logs(created_at);
-- GDPR wipe worker scan (migration 024)
CREATE INDEX idx_deletion_requests_scheduled_wipe ON data_deletion_requests(scheduled_wipe_at) WHERE status = 'pending';

-- Lab FK back-reference (labs table must exist before referrals can reference it)
ALTER TABLE referrals ADD CONSTRAINT fk_referrals_to_lab FOREIGN KEY (to_lab_id) REFERENCES labs(id) ON DELETE SET NULL;

-- Chat-session FK back-reference (chat_sessions is defined after appointments) — migration 047
ALTER TABLE appointments ADD CONSTRAINT appointments_chat_session_id_fkey
    FOREIGN KEY (chat_session_id) REFERENCES chat_sessions(id) ON DELETE SET NULL;
CREATE INDEX idx_appointments_chat_session ON appointments(chat_session_id) WHERE chat_session_id IS NOT NULL;

-- New indexes
CREATE INDEX idx_labs_user ON labs(user_id);
CREATE INDEX idx_lab_orders_patient ON lab_orders(patient_id);
CREATE INDEX idx_lab_orders_lab ON lab_orders(lab_id);
CREATE INDEX idx_lab_orders_status ON lab_orders(status);
CREATE INDEX idx_lab_orders_referral ON lab_orders(referral_id);
CREATE INDEX idx_lab_results_patient ON lab_results(patient_id);
CREATE INDEX idx_lab_results_order ON lab_results(order_id);
CREATE INDEX idx_lab_results_released ON lab_results(is_released);
CREATE INDEX idx_hospital_doctors_hospital ON hospital_doctors(hospital_id);
CREATE INDEX idx_hospital_pharmacies_hospital ON hospital_pharmacies(hospital_id);
CREATE INDEX idx_hospital_labs_hospital ON hospital_labs(hospital_id);
CREATE INDEX idx_user_consents_user ON user_consents(user_id);
CREATE INDEX idx_deletion_requests_user ON data_deletion_requests(user_id);
CREATE INDEX idx_deletion_requests_status ON data_deletion_requests(status);

-- AUTO-UPDATE TRIGGER
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$ BEGIN NEW.updated_at = NOW(); RETURN NEW; END; $$ LANGUAGE plpgsql;

CREATE TRIGGER trg_users BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_profiles BEFORE UPDATE ON user_profiles FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_doctors BEFORE UPDATE ON doctors FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_hospitals BEFORE UPDATE ON hospitals FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_pharmacies BEFORE UPDATE ON pharmacies FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_labs BEFORE UPDATE ON labs FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_appointments BEFORE UPDATE ON appointments FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_medications BEFORE UPDATE ON medications FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_lab_orders BEFORE UPDATE ON lab_orders FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_schedule BEFORE UPDATE ON schedule_items FOR EACH ROW EXECUTE FUNCTION update_updated_at();
-- Missing updated_at triggers (migration 052 Part B)
CREATE TRIGGER trg_refill_orders BEFORE UPDATE ON refill_orders FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_pharmacy_inventory BEFORE UPDATE ON pharmacy_inventory FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_family_members BEFORE UPDATE ON family_members FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_chat_sessions BEFORE UPDATE ON chat_sessions FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ENTITY STAFF — staff members belonging to any provider entity (doctor/pharmacy/hospital/lab)
CREATE TABLE IF NOT EXISTS entity_staff (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    entity_user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    staff_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    staff_name VARCHAR(200) NOT NULL,
    staff_email VARCHAR(255),
    role_name VARCHAR(100) NOT NULL,
    permissions JSONB DEFAULT '[]',
    is_active BOOLEAN DEFAULT true,
    notes TEXT,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_entity_staff_entity ON entity_staff(entity_user_id);
CREATE TRIGGER trg_entity_staff BEFORE UPDATE ON entity_staff FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- PASSWORD RESET TOKENS
CREATE TABLE IF NOT EXISTS password_reset_tokens (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_prt_token ON password_reset_tokens(token_hash);
CREATE INDEX IF NOT EXISTS idx_prt_user  ON password_reset_tokens(user_id);

-- LOGIN APPROVALS — device-approval login gate (migration 041)
CREATE TABLE IF NOT EXISTS login_approvals (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    status VARCHAR(10) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','denied','expired')),
    device_fingerprint TEXT,
    ip VARCHAR(45),
    user_agent TEXT,
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_login_approvals_user_status ON login_approvals(user_id, status);

-- USER SESSIONS — per-device refresh tokens (migration 042, device grace migration 043)
CREATE TABLE IF NOT EXISTS user_sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    refresh_token_hash VARCHAR(64) NOT NULL UNIQUE,
    device_label TEXT,
    fcm_token TEXT,
    device_id TEXT,
    prev_refresh_token_hash VARCHAR(64),
    prev_rotated_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now(),
    last_used_at TIMESTAMPTZ DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_user_sessions_user ON user_sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_user_sessions_hash ON user_sessions(refresh_token_hash);
CREATE INDEX IF NOT EXISTS idx_user_sessions_user_device ON user_sessions(user_id, device_id);

-- PERFORMANCE INDEXES (added by audit)
-- insurance_info: WHERE user_id = ? AND is_primary = true (appointments booking)
CREATE INDEX IF NOT EXISTS idx_insurance_user ON insurance_info(user_id);

-- family_members: WHERE primary_user_id = ? / member_user_id = ?
CREATE INDEX IF NOT EXISTS idx_family_members_primary ON family_members(primary_user_id);
CREATE INDEX IF NOT EXISTS idx_family_members_member ON family_members(member_user_id);

-- family_invitations: WHERE inviter_id / invitee_contact / token
CREATE INDEX IF NOT EXISTS idx_family_inv_inviter ON family_invitations(inviter_id);
CREATE INDEX IF NOT EXISTS idx_family_inv_contact ON family_invitations(invitee_contact);
CREATE INDEX IF NOT EXISTS idx_family_inv_token ON family_invitations(token);

-- prescriptions: WHERE patient_id / doctor_id (reports route prescriptions endpoint)
CREATE INDEX IF NOT EXISTS idx_prescriptions_patient ON prescriptions(patient_id);
CREATE INDEX IF NOT EXISTS idx_prescriptions_doctor ON prescriptions(doctor_id);

-- prescription_items: JOIN ON prescription_id
CREATE INDEX IF NOT EXISTS idx_prescription_items_rx ON prescription_items(prescription_id);

-- chat_sessions: WHERE patient_id (chat sessions list)
CREATE INDEX IF NOT EXISTS idx_chat_sessions_patient ON chat_sessions(patient_id);

-- chat_summaries: WHERE patient_id (summaries list)
CREATE INDEX IF NOT EXISTS idx_chat_summaries_patient ON chat_summaries(patient_id);

-- refill_orders: WHERE pharmacy_id (pharmacy incoming orders)
CREATE INDEX IF NOT EXISTS idx_refill_orders_pharmacy ON refill_orders(pharmacy_id);

-- refill_order_items: JOIN ON order_id
CREATE INDEX IF NOT EXISTS idx_refill_order_items_order ON refill_order_items(order_id);

-- pharmacy_inventory: WHERE pharmacy_id (inventory list, directory JOIN)
CREATE INDEX IF NOT EXISTS idx_pharmacy_inventory_pharmacy ON pharmacy_inventory(pharmacy_id);

-- lab_tests: WHERE lab_id
CREATE INDEX IF NOT EXISTS idx_lab_tests_lab ON lab_tests(lab_id);

-- lab_order_items: JOIN ON order_id
CREATE INDEX IF NOT EXISTS idx_lab_order_items_order ON lab_order_items(order_id);

-- lab_result_items: JOIN ON result_id
CREATE INDEX IF NOT EXISTS idx_lab_result_items_result ON lab_result_items(result_id);

-- reports: WHERE doctor_id (doctor views patient reports)
CREATE INDEX IF NOT EXISTS idx_reports_doctor ON reports(doctor_id);

-- report_medications / report_attachments: JOIN ON report_id
CREATE INDEX IF NOT EXISTS idx_report_medications_report ON report_medications(report_id);
CREATE INDEX IF NOT EXISTS idx_report_attachments_report ON report_attachments(report_id);

-- medication_logs: WHERE medication_id (last-taken subquery in medications route)
CREATE INDEX IF NOT EXISTS idx_medication_logs_med ON medication_logs(medication_id);

-- doctor_locations: JOIN ON doctor_id (appointments booking)
CREATE INDEX IF NOT EXISTS idx_doctor_locations_doctor ON doctor_locations(doctor_id);

-- doctor_availability: WHERE doctor_id
CREATE INDEX IF NOT EXISTS idx_doctor_availability_doctor ON doctor_availability(doctor_id);

-- appointments: composite on (patient_id, status) and (doctor_id, status) for filtered queries
CREATE INDEX IF NOT EXISTS idx_appointments_patient_status ON appointments(patient_id, status);
CREATE INDEX IF NOT EXISTS idx_appointments_status ON appointments(status);

-- notifications: composite (user_id, is_read) for unread-count query
CREATE INDEX IF NOT EXISTS idx_notifications_user_unread ON notifications(user_id, is_read);

-- ============================================================================
-- CLINICAL WORKFLOW (migrations 007/008, 011, 034)
-- ============================================================================

-- MEDICAL HISTORIES — append-only patient event log
CREATE TABLE IF NOT EXISTS medical_histories (
    id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    event_type     VARCHAR(30) NOT NULL,
    event_date     DATE NOT NULL,
    appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL,
    referral_id    UUID REFERENCES referrals(id) ON DELETE SET NULL,
    doctor_name    VARCHAR(200),
    diagnosis      TEXT,
    notes          TEXT,
    document_url   TEXT,
    created_at     TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_medical_histories_patient ON medical_histories (patient_id, event_date DESC);
CREATE INDEX IF NOT EXISTS idx_medical_histories_event_date ON medical_histories (event_date); -- archival range scan (mig 022)

-- FOLLOWUP REMINDERS — 7-day push scheduler
CREATE TABLE IF NOT EXISTS followup_reminders (
    id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    appointment_id UUID REFERENCES appointments(id) ON DELETE CASCADE,
    fire_at        TIMESTAMPTZ NOT NULL,
    fired          BOOLEAN DEFAULT false,
    created_at     TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_followup_reminders_pending ON followup_reminders (fire_at) WHERE fired = false;

-- APPOINTMENT REMINDERS — staged 24h/2h/30min pushes (migration 011)
CREATE TABLE IF NOT EXISTS appointment_reminders (
    id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID NOT NULL REFERENCES appointments(id) ON DELETE CASCADE,
    patient_id     UUID NOT NULL REFERENCES users(id),
    remind_at      TIMESTAMPTZ NOT NULL,
    stage          VARCHAR(10) NOT NULL CHECK (stage IN ('24h', '2h', '30min')),
    sent_at        TIMESTAMPTZ,
    is_cancelled   BOOLEAN NOT NULL DEFAULT false,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_appt_reminders_due ON appointment_reminders(remind_at) WHERE sent_at IS NULL AND is_cancelled = false;

-- DOCTOR REVIEWS — one review per completed appointment (migration 034)
CREATE TABLE IF NOT EXISTS doctor_reviews (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    appointment_id UUID UNIQUE NOT NULL REFERENCES appointments(id),
    patient_id     UUID NOT NULL REFERENCES users(id),
    doctor_id      UUID NOT NULL REFERENCES doctors(id),
    rating         SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment        TEXT CHECK (length(comment) <= 500),
    is_visible     BOOLEAN NOT NULL DEFAULT true,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_doctor_reviews_doctor_visible ON doctor_reviews (doctor_id, created_at DESC) WHERE is_visible = true;

-- ============================================================================
-- OPS / COMPLIANCE (migrations 010, 016, 017, 019, 020, 022, 025)
-- ============================================================================

-- SCHEMA MIGRATIONS — applied/skipped tracking (migration 010)
CREATE TABLE IF NOT EXISTS schema_migrations (
    id             SERIAL PRIMARY KEY,
    migration_name VARCHAR(255) NOT NULL UNIQUE,
    applied_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    status         VARCHAR(20) NOT NULL DEFAULT 'applied' CHECK (status IN ('applied', 'failed'))
);

-- WAITLIST — public launch signups (migration 016)
CREATE TABLE IF NOT EXISTS waitlist (
    id            SERIAL PRIMARY KEY,
    email         TEXT NOT NULL,
    subscribed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ip_hash       TEXT,
    notified      BOOLEAN NOT NULL DEFAULT FALSE
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_waitlist_email ON waitlist (LOWER(TRIM(email)));
CREATE INDEX IF NOT EXISTS idx_waitlist_notified ON waitlist (notified) WHERE notified = FALSE;

-- COOKIE CONSENTS — GDPR/PECR audit (migration 017)
CREATE TABLE IF NOT EXISTS cookie_consents (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id             UUID REFERENCES users(id) ON DELETE SET NULL,
    session_id          TEXT,
    categories_accepted TEXT[] NOT NULL DEFAULT '{}',
    consented_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ip_address          TEXT,
    user_agent          TEXT,
    policy_version      TEXT NOT NULL DEFAULT '1.0',
    withdrawn_at        TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_cookie_consents_user_id ON cookie_consents (user_id) WHERE user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_cookie_consents_consented_at ON cookie_consents (consented_at DESC);

-- GDPR ERASURE REQUESTS — Article 17 tracking (migration 019)
CREATE TABLE IF NOT EXISTS gdpr_erasure_requests (
    id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id           UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    requested_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    scheduled_wipe_at TIMESTAMPTZ NOT NULL,
    wiped_at          TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_gdpr_erasure_user_id ON gdpr_erasure_requests (user_id);
CREATE INDEX IF NOT EXISTS idx_gdpr_erasure_scheduled_wipe_at ON gdpr_erasure_requests (scheduled_wipe_at) WHERE wiped_at IS NULL;

-- AUDIT LOGS ARCHIVE — 730-day rolling retention cold store (migration 020). No FKs by design.
CREATE TABLE IF NOT EXISTS audit_logs_archive (
    id            UUID NOT NULL,
    user_id       UUID,
    action        VARCHAR(100) NOT NULL,
    resource_type VARCHAR(100),
    resource_id   UUID,
    details       JSONB,
    ip_address    INET,
    created_at    TIMESTAMPTZ,
    archived_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_audit_logs_archive_created_at ON audit_logs_archive (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_archive_user ON audit_logs_archive (user_id);

CREATE OR REPLACE FUNCTION purge_old_audit_logs(
  retention_days INTEGER DEFAULT 730
) RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_cutoff      TIMESTAMPTZ := NOW() - make_interval(days => retention_days);
  v_purged_rows INTEGER;
BEGIN
  WITH moved AS (
    DELETE FROM audit_logs
    WHERE created_at < v_cutoff
    RETURNING
      id, user_id, action, resource_type, resource_id,
      details, ip_address, created_at
  )
  INSERT INTO audit_logs_archive (
    id, user_id, action, resource_type, resource_id,
    details, ip_address, created_at, archived_at
  )
  SELECT
    id, user_id, action, resource_type, resource_id,
    details, ip_address, created_at,
    NOW()
  FROM moved;

  GET DIAGNOSTICS v_purged_rows = ROW_COUNT;
  RETURN v_purged_rows;
END;
$$;

-- MEDICAL HISTORIES ARCHIVE — 7-year HIPAA retention cold store (migration 022). No FKs by design.
CREATE TABLE IF NOT EXISTS medical_histories_archive (
    id             UUID NOT NULL,
    patient_id     UUID NOT NULL,
    event_type     VARCHAR(30) NOT NULL,
    event_date     DATE NOT NULL,
    appointment_id UUID,
    referral_id    UUID,
    doctor_name    VARCHAR(200),
    diagnosis      TEXT,
    notes          TEXT,
    document_url   TEXT,
    created_at     TIMESTAMPTZ,
    archived_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_mh_archive_patient_date ON medical_histories_archive (patient_id, event_date DESC);
CREATE INDEX IF NOT EXISTS idx_mh_archive_archived_at ON medical_histories_archive (archived_at DESC);

CREATE OR REPLACE FUNCTION archive_old_medical_histories(
  retention_years INTEGER DEFAULT 7
) RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_cutoff        DATE    := CURRENT_DATE - make_interval(years => retention_years);
  v_archived_rows INTEGER;
BEGIN
  WITH moved AS (
    DELETE FROM medical_histories
    WHERE event_date < v_cutoff
    RETURNING
      id, patient_id, event_type, event_date,
      appointment_id, referral_id, doctor_name,
      diagnosis, notes, document_url, created_at
  )
  INSERT INTO medical_histories_archive (
    id, patient_id, event_type, event_date,
    appointment_id, referral_id, doctor_name,
    diagnosis, notes, document_url, created_at,
    archived_at
  )
  SELECT
    id, patient_id, event_type, event_date,
    appointment_id, referral_id, doctor_name,
    diagnosis, notes, document_url, created_at,
    NOW()
  FROM moved;

  GET DIAGNOSTICS v_archived_rows = ROW_COUNT;
  RETURN v_archived_rows;
END;
$$;

-- PATIENT REGISTRATION SESSIONS — multi-step signup state machine (migration 025)
CREATE TABLE IF NOT EXISTS patient_registration_sessions (
    id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_token_hash VARCHAR(64) NOT NULL UNIQUE,
    user_id            UUID REFERENCES users(id) ON DELETE CASCADE,
    current_step       SMALLINT NOT NULL DEFAULT 1,
    email_verified     BOOLEAN NOT NULL DEFAULT FALSE,
    phone_otp_hash     VARCHAR(64),
    phone_verified     BOOLEAN NOT NULL DEFAULT FALSE,
    otp_attempts       SMALLINT NOT NULL DEFAULT 0,
    expires_at         TIMESTAMPTZ NOT NULL,
    completed_at       TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_reg_sessions_token  ON patient_registration_sessions (session_token_hash);
CREATE INDEX IF NOT EXISTS idx_reg_sessions_user   ON patient_registration_sessions (user_id);
CREATE INDEX IF NOT EXISTS idx_reg_sessions_expiry ON patient_registration_sessions (expires_at);

CREATE OR REPLACE FUNCTION trg_reg_session_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;
CREATE TRIGGER trg_reg_session_updated_at BEFORE UPDATE ON patient_registration_sessions
    FOR EACH ROW EXECUTE FUNCTION trg_reg_session_updated_at();

-- ============================================================================
-- PRO: DOCTOR (migration 026)
-- ============================================================================
CREATE TABLE IF NOT EXISTS note_templates (
    id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id  UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    title      VARCHAR(255) NOT NULL,
    content    TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_note_templates_doctor ON note_templates (doctor_id);

CREATE TABLE IF NOT EXISTS telemedicine_sessions (
    id                    UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id        UUID REFERENCES appointments(id) ON DELETE SET NULL,
    doctor_id             UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    patient_id            UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    session_url_encrypted TEXT,
    status                VARCHAR(20) DEFAULT 'scheduled',
    scheduled_at          TIMESTAMPTZ,
    duration_minutes      INTEGER,
    created_at            TIMESTAMPTZ DEFAULT NOW(),
    updated_at            TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_telemed_doctor ON telemedicine_sessions (doctor_id);
CREATE INDEX IF NOT EXISTS idx_telemed_patient ON telemedicine_sessions (patient_id);
CREATE INDEX IF NOT EXISTS idx_telemed_appointment ON telemedicine_sessions (appointment_id);

CREATE TABLE IF NOT EXISTS appointment_waitlist (
    id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id      UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    patient_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    preferred_date DATE,
    preferred_time TIME,
    notes          TEXT,
    status         VARCHAR(20) DEFAULT 'waiting',
    notified_at    TIMESTAMPTZ,
    created_at     TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_waitlist_doctor ON appointment_waitlist (doctor_id, status);
CREATE INDEX IF NOT EXISTS idx_waitlist_patient ON appointment_waitlist (patient_id);

CREATE TABLE IF NOT EXISTS insurance_claims (
    id                        UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id                 UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    patient_id                UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    appointment_id            UUID REFERENCES appointments(id) ON DELETE SET NULL,
    insurer_name              VARCHAR(255),
    claim_reference_encrypted TEXT,
    claim_amount              DECIMAL(10,2),
    status                    VARCHAR(20) DEFAULT 'submitted',
    submitted_at              TIMESTAMPTZ,
    approved_at               TIMESTAMPTZ,
    notes                     TEXT,
    created_at                TIMESTAMPTZ DEFAULT NOW(),
    updated_at                TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_claims_doctor ON insurance_claims (doctor_id, status);
CREATE INDEX IF NOT EXISTS idx_claims_patient ON insurance_claims (patient_id);

CREATE OR REPLACE FUNCTION trg_pro_doctor_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;
CREATE TRIGGER trg_note_templates_updated_at BEFORE UPDATE ON note_templates
    FOR EACH ROW EXECUTE FUNCTION trg_pro_doctor_updated_at();
CREATE TRIGGER trg_telemed_updated_at BEFORE UPDATE ON telemedicine_sessions
    FOR EACH ROW EXECUTE FUNCTION trg_pro_doctor_updated_at();
CREATE TRIGGER trg_insurance_claims_updated_at BEFORE UPDATE ON insurance_claims
    FOR EACH ROW EXECUTE FUNCTION trg_pro_doctor_updated_at();

-- ============================================================================
-- PRO: HOSPITAL (migration 027)
-- ============================================================================
CREATE TABLE IF NOT EXISTS beds (
    id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id   UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    department_id UUID REFERENCES hospital_departments(id) ON DELETE SET NULL,
    ward          VARCHAR(100),
    bed_number    VARCHAR(50),
    status        VARCHAR(20) DEFAULT 'available',
    notes         TEXT,
    created_at    TIMESTAMPTZ DEFAULT NOW(),
    updated_at    TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_beds_hospital ON beds (hospital_id, status);
CREATE INDEX IF NOT EXISTS idx_beds_department ON beds (department_id);

CREATE TABLE IF NOT EXISTS bed_admissions (
    id                    UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    bed_id                UUID NOT NULL REFERENCES beds(id) ON DELETE CASCADE,
    patient_id            UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    admitted_at           TIMESTAMPTZ,
    expected_discharge_at TIMESTAMPTZ,
    actual_discharged_at  TIMESTAMPTZ,
    diagnosis_encrypted   TEXT,
    notes                 TEXT,
    created_at            TIMESTAMPTZ DEFAULT NOW(),
    updated_at            TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_bed_admissions_bed ON bed_admissions (bed_id);
CREATE INDEX IF NOT EXISTS idx_bed_admissions_patient ON bed_admissions (patient_id);

CREATE TABLE IF NOT EXISTS shift_schedules (
    id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id   UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    staff_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    department_id UUID REFERENCES hospital_departments(id) ON DELETE SET NULL,
    shift_date    DATE,
    start_time    TIME,
    end_time      TIME,
    role          VARCHAR(100),
    status        VARCHAR(20) DEFAULT 'scheduled',
    notes         TEXT,
    created_at    TIMESTAMPTZ DEFAULT NOW(),
    updated_at    TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_shifts_hospital ON shift_schedules (hospital_id, shift_date);
CREATE INDEX IF NOT EXISTS idx_shifts_staff ON shift_schedules (staff_id, shift_date);

CREATE TABLE IF NOT EXISTS operating_rooms (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    name        VARCHAR(255) NOT NULL,
    status      VARCHAR(20) DEFAULT 'available',
    notes       TEXT,
    created_at  TIMESTAMPTZ DEFAULT NOW(),
    updated_at  TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_operating_rooms_hospital ON operating_rooms (hospital_id);

CREATE TABLE IF NOT EXISTS or_bookings (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    or_id            UUID NOT NULL REFERENCES operating_rooms(id) ON DELETE CASCADE,
    doctor_id        UUID REFERENCES doctors(id) ON DELETE SET NULL,
    patient_id       UUID REFERENCES users(id) ON DELETE SET NULL,
    scheduled_at     TIMESTAMPTZ,
    duration_minutes INTEGER,
    procedure_name   VARCHAR(255),
    status           VARCHAR(20) DEFAULT 'scheduled',
    notes            TEXT,
    created_at       TIMESTAMPTZ DEFAULT NOW(),
    updated_at       TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_or_bookings_room ON or_bookings (or_id, scheduled_at);
CREATE INDEX IF NOT EXISTS idx_or_bookings_doctor ON or_bookings (doctor_id);

CREATE TABLE IF NOT EXISTS hospital_equipment (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id         UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    department_id       UUID REFERENCES hospital_departments(id) ON DELETE SET NULL,
    name                VARCHAR(255) NOT NULL,
    serial_number       VARCHAR(255),
    category            VARCHAR(100),
    status              VARCHAR(20) DEFAULT 'operational',
    next_maintenance_at DATE,
    notes               TEXT,
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_hospital_equipment_hospital ON hospital_equipment (hospital_id, status);
CREATE INDEX IF NOT EXISTS idx_hospital_equipment_department ON hospital_equipment (department_id);

CREATE TABLE IF NOT EXISTS equipment_maintenance_logs (
    id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    equipment_id UUID NOT NULL REFERENCES hospital_equipment(id) ON DELETE CASCADE,
    performed_by UUID REFERENCES users(id) ON DELETE SET NULL,
    performed_at TIMESTAMPTZ,
    type         VARCHAR(50),
    notes        TEXT,
    created_at   TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_equip_maint_equipment ON equipment_maintenance_logs (equipment_id, performed_at DESC);

CREATE OR REPLACE FUNCTION trg_pro_hospital_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;
CREATE TRIGGER trg_beds_updated_at BEFORE UPDATE ON beds
    FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();
CREATE TRIGGER trg_bed_admissions_updated_at BEFORE UPDATE ON bed_admissions
    FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();
CREATE TRIGGER trg_shift_schedules_updated_at BEFORE UPDATE ON shift_schedules
    FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();
CREATE TRIGGER trg_operating_rooms_updated_at BEFORE UPDATE ON operating_rooms
    FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();
CREATE TRIGGER trg_or_bookings_updated_at BEFORE UPDATE ON or_bookings
    FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();
CREATE TRIGGER trg_hospital_equipment_updated_at BEFORE UPDATE ON hospital_equipment
    FOR EACH ROW EXECUTE FUNCTION trg_pro_hospital_updated_at();

-- ============================================================================
-- PRO: PHARMACY (migration 028)
-- ============================================================================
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
CREATE TRIGGER trg_suppliers_updated_at BEFORE UPDATE ON suppliers
    FOR EACH ROW EXECUTE FUNCTION trg_pro_pharmacy_updated_at();
CREATE TRIGGER trg_purchase_orders_updated_at BEFORE UPDATE ON purchase_orders
    FOR EACH ROW EXECUTE FUNCTION trg_pro_pharmacy_updated_at();
CREATE TRIGGER trg_reorder_alerts_updated_at BEFORE UPDATE ON pharmacy_reorder_alerts
    FOR EACH ROW EXECUTE FUNCTION trg_pro_pharmacy_updated_at();

-- ============================================================================
-- PRO: LAB (migration 029; lab_id FKs retargeted users(id) → labs(id) by migration 037)
-- ============================================================================
CREATE TABLE IF NOT EXISTS lab_report_templates (
    id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    lab_id        UUID NOT NULL REFERENCES labs(id) ON DELETE CASCADE,
    test_name     VARCHAR(255) NOT NULL,
    description   TEXT,
    fields_schema JSONB,
    header_notes  TEXT,
    created_at    TIMESTAMPTZ DEFAULT NOW(),
    updated_at    TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_lab_report_templates_lab ON lab_report_templates (lab_id);

CREATE TABLE IF NOT EXISTS lab_equipment (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    lab_id              UUID NOT NULL REFERENCES labs(id) ON DELETE CASCADE,
    name                VARCHAR(255) NOT NULL,
    serial_number       VARCHAR(255),
    category            VARCHAR(100),
    last_calibrated_at  TIMESTAMPTZ,
    next_calibration_at TIMESTAMPTZ,
    status              VARCHAR(20) DEFAULT 'active',
    notes               TEXT,
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_lab_equipment_lab ON lab_equipment (lab_id, status);

CREATE TABLE IF NOT EXISTS calibration_logs (
    id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    equipment_id UUID NOT NULL REFERENCES lab_equipment(id) ON DELETE CASCADE,
    performed_by UUID REFERENCES users(id) ON DELETE SET NULL,
    performed_at TIMESTAMPTZ,
    result       VARCHAR(100),
    pass         BOOLEAN,
    notes        TEXT,
    created_at   TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_calibration_logs_equipment ON calibration_logs (equipment_id, performed_at DESC);

CREATE TABLE IF NOT EXISTS qc_records (
    id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    lab_id         UUID NOT NULL REFERENCES labs(id) ON DELETE CASCADE,
    test_name      VARCHAR(255) NOT NULL,
    control_lot    VARCHAR(100),
    target_value   DECIMAL,
    actual_value   DECIMAL,
    acceptable_min DECIMAL,
    acceptable_max DECIMAL,
    pass           BOOLEAN,
    performed_at   TIMESTAMPTZ,
    analyst_id     UUID REFERENCES users(id) ON DELETE SET NULL,
    notes          TEXT,
    created_at     TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_qc_records_lab ON qc_records (lab_id, performed_at DESC);

CREATE TABLE IF NOT EXISTS sample_batches (
    id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    lab_id       UUID NOT NULL REFERENCES labs(id) ON DELETE CASCADE,
    batch_code   VARCHAR(100) UNIQUE,
    status       VARCHAR(20) DEFAULT 'open',
    created_at   TIMESTAMPTZ DEFAULT NOW(),
    completed_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_sample_batches_lab ON sample_batches (lab_id, status);

CREATE TABLE IF NOT EXISTS batch_samples (
    id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    batch_id     UUID NOT NULL REFERENCES sample_batches(id) ON DELETE CASCADE,
    referral_id  UUID REFERENCES referrals(id) ON DELETE SET NULL,
    sample_code  VARCHAR(100),
    status       VARCHAR(20) DEFAULT 'pending',
    collected_at TIMESTAMPTZ,
    processed_at TIMESTAMPTZ,
    notes        TEXT,
    created_at   TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_batch_samples_batch ON batch_samples (batch_id);
CREATE INDEX IF NOT EXISTS idx_batch_samples_referral ON batch_samples (referral_id);

CREATE OR REPLACE FUNCTION trg_pro_lab_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;
CREATE TRIGGER trg_lab_report_templates_updated_at BEFORE UPDATE ON lab_report_templates
    FOR EACH ROW EXECUTE FUNCTION trg_pro_lab_updated_at();
CREATE TRIGGER trg_lab_equipment_updated_at BEFORE UPDATE ON lab_equipment
    FOR EACH ROW EXECUTE FUNCTION trg_pro_lab_updated_at();

-- ============================================================================
-- PRO: BILLING + TASKS (migrations 030, 031)
-- ============================================================================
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
CREATE TRIGGER trg_invoices_updated_at BEFORE UPDATE ON invoices
    FOR EACH ROW EXECUTE FUNCTION trg_pro_billing_updated_at();

CREATE TABLE IF NOT EXISTS pro_tasks (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    assigned_by UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    assigned_to UUID REFERENCES users(id) ON DELETE SET NULL,
    title       VARCHAR(255) NOT NULL,
    description TEXT,
    priority    VARCHAR(20) DEFAULT 'medium',
    status      VARCHAR(20) DEFAULT 'open',
    due_date    DATE,
    created_at  TIMESTAMPTZ DEFAULT NOW(),
    updated_at  TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_pro_tasks_assigned_to ON pro_tasks (assigned_to, status);
CREATE INDEX IF NOT EXISTS idx_pro_tasks_assigned_by ON pro_tasks (assigned_by);

CREATE OR REPLACE FUNCTION trg_pro_tasks_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;
CREATE TRIGGER trg_pro_tasks_updated_at BEFORE UPDATE ON pro_tasks
    FOR EACH ROW EXECUTE FUNCTION trg_pro_tasks_updated_at();

-- ============================================================================
-- DYNAMIC MEDICATION SCHEDULING (migration 039)
-- NOTE: 039's updated_at triggers were guarded on a set_updated_at() function
-- that does not exist in this codebase, so no triggers are created for these
-- three tables — matching the live end state.
-- ============================================================================
CREATE TABLE IF NOT EXISTS user_lifestyle_profiles (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id      UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    timezone        VARCHAR(64) NOT NULL DEFAULT 'UTC',
    wake_time_encrypted       TEXT,
    breakfast_time_encrypted  TEXT,
    lunch_time_encrypted      TEXT,
    dinner_time_encrypted     TEXT,
    bedtime_time_encrypted    TEXT,
    meal_offset_minutes       INTEGER DEFAULT 30,
    onboarded_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS medication_schedule_rules (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    medication_id   UUID NOT NULL REFERENCES medications(id) ON DELETE CASCADE,
    patient_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    paradigm        dosing_paradigm NOT NULL,
    -- Paradigm 1: interval
    interval_minutes      INTEGER,
    drift_cap_minutes     INTEGER DEFAULT 120,
    respect_sleep_window  BOOLEAN DEFAULT true,
    -- Paradigm 2: lifestyle-anchored
    anchor_points         lifestyle_anchor[] DEFAULT '{}',
    anchor_offset_minutes INTEGER DEFAULT -30,
    -- Persistent notification engine (both paradigms)
    reminder_interval_minutes INTEGER DEFAULT 10,
    reminder_max_attempts     INTEGER DEFAULT 6,
    escalate_to_caregiver     BOOLEAN DEFAULT false,
    starts_on       DATE NOT NULL,
    ends_on         DATE,
    active          BOOLEAN DEFAULT true,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT chk_interval CHECK (paradigm <> 'interval' OR interval_minutes > 0),
    CONSTRAINT chk_anchor   CHECK (paradigm <> 'lifestyle_anchored'
                                   OR array_length(anchor_points,1) > 0)
);
CREATE INDEX IF NOT EXISTS idx_msr_med ON medication_schedule_rules (medication_id) WHERE active;

CREATE TABLE IF NOT EXISTS medication_dose_instances (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    rule_id         UUID NOT NULL REFERENCES medication_schedule_rules(id) ON DELETE CASCADE,
    medication_id   UUID NOT NULL REFERENCES medications(id) ON DELETE CASCADE,
    patient_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    expected_at     TIMESTAMPTZ NOT NULL,
    scheduled_at    TIMESTAMPTZ NOT NULL,
    status          dose_status NOT NULL DEFAULT 'pending',
    taken_at        TIMESTAMPTZ,
    shifted_from    TIMESTAMPTZ,
    anchor          lifestyle_anchor,
    reminder_count    INTEGER DEFAULT 0,
    next_reminder_at  TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_dose_due ON medication_dose_instances (next_reminder_at)
    WHERE status IN ('pending','snoozed');
CREATE UNIQUE INDEX IF NOT EXISTS idx_dose_unique ON medication_dose_instances (rule_id, expected_at);
