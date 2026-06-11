-- MediMe Database Schema - PostgreSQL 15+
-- ============================================================================
-- NOTE: snapshot reference only — fresh installs MUST apply database/migrations/
-- sequentially; this file lags migrations (26+ tables live only in migrations).
-- ============================================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TYPE user_role AS ENUM ('patient','doctor','hospital','pharmacy','lab','staff','admin');
CREATE TYPE appointment_status AS ENUM ('pending','confirmed','completed','cancelled','no_show');
CREATE TYPE order_status AS ENUM ('pending','processing','shipped','delivered','cancelled');
CREATE TYPE notification_type AS ENUM ('alert','appointment','medication','update','invitation','system');
CREATE TYPE subscription_tier AS ENUM ('basic','premium');
CREATE TYPE schedule_item_type AS ENUM ('medication','appointment','reminder','test');
CREATE TYPE invitation_status AS ENUM ('pending','accepted','declined','expired');
CREATE TYPE chat_role AS ENUM ('user','assistant','system');
CREATE TYPE verification_status AS ENUM ('pending','verified','rejected');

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
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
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
CREATE TABLE appointments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    location_id UUID REFERENCES doctor_locations(id),
    appointment_date DATE NOT NULL,
    start_time TIME NOT NULL,
    status appointment_status DEFAULT 'pending',
    appointment_type VARCHAR(100),
    notes TEXT,
    consultation_fee DECIMAL(10,2),
    total_due DECIMAL(10,2),
    confirmation_id VARCHAR(20),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- PRESCRIPTIONS
CREATE TABLE prescriptions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID REFERENCES appointments(id),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID NOT NULL REFERENCES doctors(id),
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

CREATE TABLE referrals (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    from_doctor_id UUID NOT NULL REFERENCES doctors(id),
    to_doctor_id UUID REFERENCES doctors(id),
    to_lab_id UUID,
    patient_id UUID NOT NULL REFERENCES users(id),
    reason TEXT NOT NULL, urgency VARCHAR(20) DEFAULT 'normal',
    status VARCHAR(20) DEFAULT 'pending',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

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
    patient_id UUID NOT NULL REFERENCES users(id),
    taken_at TIMESTAMPTZ DEFAULT NOW(),
    was_taken BOOLEAN DEFAULT true
);

-- REFILL ORDERS
CREATE TABLE refill_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    pharmacy_id UUID NOT NULL REFERENCES pharmacies(id),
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
    member_user_id UUID REFERENCES users(id),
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
    uploaded_by UUID REFERENCES users(id),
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
    patient_id UUID NOT NULL REFERENCES users(id),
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

-- CRM TABLES (Premium tier)
CREATE TABLE doctor_crm_patients (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    patient_name VARCHAR(255) NOT NULL,
    patient_phone VARCHAR(20), patient_email VARCHAR(255),
    notes TEXT,
    app_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE doctor_crm_revenue (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    crm_patient_id UUID REFERENCES doctor_crm_patients(id),
    amount DECIMAL(10,2) NOT NULL,
    description TEXT, payment_type VARCHAR(50),
    revenue_date DATE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE pharmacy_crm_sales (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    pharmacy_id UUID NOT NULL REFERENCES pharmacies(id) ON DELETE CASCADE,
    customer_name VARCHAR(255),
    items JSONB NOT NULL DEFAULT '[]',
    total DECIMAL(10,2) DEFAULT 0,
    payment_type VARCHAR(50),
    sale_date TIMESTAMPTZ DEFAULT NOW()
);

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

CREATE TABLE lab_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    lab_id UUID NOT NULL REFERENCES labs(id),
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

CREATE TABLE lab_results (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID NOT NULL REFERENCES lab_orders(id) ON DELETE CASCADE,
    patient_id UUID NOT NULL REFERENCES users(id),
    lab_id UUID NOT NULL REFERENCES labs(id),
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

CREATE TABLE lab_crm_patients (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    lab_id UUID NOT NULL REFERENCES labs(id) ON DELETE CASCADE,
    patient_name VARCHAR(255) NOT NULL,
    patient_phone VARCHAR(20), patient_email VARCHAR(255),
    notes TEXT,
    app_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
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

CREATE TABLE data_deletion_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id),
    requested_at TIMESTAMPTZ DEFAULT NOW(),
    completed_at TIMESTAMPTZ,
    status VARCHAR(20) DEFAULT 'pending',
    requested_by_ip INET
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

-- Lab FK back-reference (labs table must exist before referrals can reference it)
ALTER TABLE referrals ADD CONSTRAINT fk_referrals_to_lab FOREIGN KEY (to_lab_id) REFERENCES labs(id) ON DELETE SET NULL;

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

-- pharmacy_crm_sales: WHERE pharmacy_id
CREATE INDEX IF NOT EXISTS idx_pharmacy_crm_sales_pharmacy ON pharmacy_crm_sales(pharmacy_id);

-- lab_tests: WHERE lab_id
CREATE INDEX IF NOT EXISTS idx_lab_tests_lab ON lab_tests(lab_id);

-- lab_order_items: JOIN ON order_id
CREATE INDEX IF NOT EXISTS idx_lab_order_items_order ON lab_order_items(order_id);

-- lab_result_items: JOIN ON result_id
CREATE INDEX IF NOT EXISTS idx_lab_result_items_result ON lab_result_items(result_id);

-- lab_crm_patients: WHERE lab_id
CREATE INDEX IF NOT EXISTS idx_lab_crm_patients_lab ON lab_crm_patients(lab_id);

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

-- doctor_crm_patients / doctor_crm_revenue: WHERE doctor_id
CREATE INDEX IF NOT EXISTS idx_doctor_crm_patients_doctor ON doctor_crm_patients(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_crm_revenue_doctor ON doctor_crm_revenue(doctor_id);
