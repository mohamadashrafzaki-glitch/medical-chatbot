-- MediMe Seed Data
-- Demo data matching the reference UI

-- Password: demo123 (bcrypt hash)
INSERT INTO users (id, email, password_hash, role, preferred_language) VALUES
('a0000001-0000-0000-0000-000000000001', 'demo@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'patient', 'en'),
('a0000001-0000-0000-0000-000000000002', 'dr.sara@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'doctor', 'en'),
('a0000001-0000-0000-0000-000000000003', 'dr.amr@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'doctor', 'en'),
('a0000001-0000-0000-0000-000000000004', 'dr.mona@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'doctor', 'en'),
('a0000001-0000-0000-0000-000000000005', 'dr.hany@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'doctor', 'en'),
('a0000001-0000-0000-0000-000000000006', 'admin@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'admin', 'en'),
('a0000001-0000-0000-0000-000000000007', 'elezaby@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'pharmacy', 'en'),
('a0000001-0000-0000-0000-000000000008', 'seif@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'pharmacy', 'en'),
('a0000001-0000-0000-0000-000000000009', 'cityhospital@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'hospital', 'en'),
('a0000001-0000-0000-0000-000000000010', 'ashraf@medime.com', '$2a$12$LNK1nMyQFjNCg7AOyaGCAenMSxA4BbWV.ZGJlvCKSQCMVk/AvnTkC', 'patient', 'en');

-- USER PROFILES
INSERT INTO user_profiles (user_id, first_name, last_name, phone, date_of_birth, blood_type, city, country) VALUES
('a0000001-0000-0000-0000-000000000001', 'Mohamed', 'Moussa', '+201234567890', '1980-01-01', 'O+', 'Alexandria', 'Egypt'),
('a0000001-0000-0000-0000-000000000002', 'Sara', 'Emad', '+201111111111', '1985-03-15', 'A+', 'Alexandria', 'Egypt'),
('a0000001-0000-0000-0000-000000000003', 'Amr', 'Mostafa', '+201222222222', '1978-07-20', 'B+', 'Cairo', 'Egypt'),
('a0000001-0000-0000-0000-000000000004', 'Mona', 'Kamal', '+201333333333', '1990-11-10', 'AB+', 'Alexandria', 'Egypt'),
('a0000001-0000-0000-0000-000000000005', 'Hany', 'Fathy', '+201444444444', '1972-05-05', 'O-', 'Cairo', 'Egypt'),
('a0000001-0000-0000-0000-000000000006', 'System', 'Admin', '+201000000000', '1990-01-01', NULL, 'Alexandria', 'Egypt'),
('a0000001-0000-0000-0000-000000000010', 'Mohamed', 'Ashraf', '+201555555555', '1978-05-10', 'A-', 'Alexandria', 'Egypt');

-- INSURANCE
INSERT INTO insurance_info (user_id, provider, member_id, coverage_percentage) VALUES
('a0000001-0000-0000-0000-000000000001', 'Blue Cross Blue Shield', 'ABC12345678', 20.00);

-- DOCTORS
INSERT INTO doctors (id, user_id, specialization, bio, license_number, license_verified, education, fellowship, experience_years, consultation_price, is_available_today) VALUES
('d0000001-0000-0000-0000-000000000001', 'a0000001-0000-0000-0000-000000000002', 'Cardiologist', 'Specializing in complex heart rhythms and preventative care.', 'LIC-SARA-001', 'verified', 'MD, Harvard Medical School', 'Cardiothoracic Surgery, Mayo Clinic', 12, 250.00, true),
('d0000001-0000-0000-0000-000000000002', 'a0000001-0000-0000-0000-000000000003', 'General Practitioner', '15 years experience in family and internal medicine.', 'LIC-AMR-002', 'verified', 'MD, Cairo University', 'N/A', 15, 120.00, false),
('d0000001-0000-0000-0000-000000000003', 'a0000001-0000-0000-0000-000000000004', 'Dermatologist', 'Expert in pediatric dermatology and cosmetic procedures.', 'LIC-MONA-003', 'verified', 'MBBS, USC School of Medicine', 'Aesthetic Dermatology, Stanford', 8, 180.00, false),
('d0000001-0000-0000-0000-000000000004', 'a0000001-0000-0000-0000-000000000005', 'Neurologist', 'Focus on chronic headaches, migraines, and epilepsy.', 'LIC-HANY-004', 'verified', 'MD, Columbia University', 'Pain Management, Johns Hopkins', 20, 300.00, true);

-- DOCTOR LOCATIONS
INSERT INTO doctor_locations (doctor_id, facility_name, facility_type, city, country) VALUES
('d0000001-0000-0000-0000-000000000001', 'City Hospital', 'Hospital', 'Alexandria', 'Egypt'),
('d0000001-0000-0000-0000-000000000002', 'Northside Clinic', 'Clinic', 'Cairo', 'Egypt'),
('d0000001-0000-0000-0000-000000000003', 'DermCare Center', 'Clinic', 'Alexandria', 'Egypt'),
('d0000001-0000-0000-0000-000000000004', 'Central Medical Center', 'Hospital', 'Cairo', 'Egypt');

-- PHARMACIES
INSERT INTO pharmacies (id, user_id, name, license_number, license_verified, address, city, country, delivery_fee, delivery_time) VALUES
('f0000001-0000-0000-0000-000000000001', 'a0000001-0000-0000-0000-000000000007', 'El-Ezaby', 'PH-001', 'verified', '123 Main St, Alexandria', 'Alexandria', 'Egypt', 5.00, '1-2 Days'),
('f0000001-0000-0000-0000-000000000002', 'a0000001-0000-0000-0000-000000000008', 'Seif Pharmacy', 'PH-002', 'verified', '456 Smouha Rd, Alexandria', 'Alexandria', 'Egypt', 0.00, 'Same Day');

-- HOSPITALS
INSERT INTO hospitals (id, user_id, name, license_number, license_verified, city, country) VALUES
('e0000001-0000-0000-0000-000000000001', 'a0000001-0000-0000-0000-000000000009', 'City Hospital', 'HOSP-001', 'verified', 'Alexandria', 'Egypt');

-- MEDICATIONS (for demo patient)
INSERT INTO medications (patient_id, name, dosage, frequency, prescribing_doctor, stock_doses, total_doses, price, color_class, bg_class) VALUES
('a0000001-0000-0000-0000-000000000001', 'Lisinopril', '10mg', 'Once Daily', 'Dr. Hussein', 28, 30, 25.50, 'text-cyan-700', 'bg-cyan-100'),
('a0000001-0000-0000-0000-000000000001', 'Multivitamin', '1 tab', 'Daily', 'Dr. Hussein', 5, 90, 15.00, 'text-orange-700', 'bg-orange-100'),
('a0000001-0000-0000-0000-000000000001', 'Amoxicillin', '500mg', 'Twice Daily', 'Dr. Abdel-Fattah', 1, 14, 30.75, 'text-red-700', 'bg-red-100');

-- FAMILY MEMBERS
INSERT INTO family_members (primary_user_id, name, relationship, blood_type, primary_doctor, avatar_url) VALUES
('a0000001-0000-0000-0000-000000000001', 'Mohamed Moussa', 'Self', 'O+', 'Dr. Amr Mostafa', 'https://placehold.co/100x100/10B981/FFFFFF?text=MM'),
('a0000001-0000-0000-0000-000000000001', 'Mohamed Ashraf', 'Brother', 'A-', 'Dr. Sara Emad', 'https://placehold.co/100x100/4F46E5/FFFFFF?text=MA'),
('a0000001-0000-0000-0000-000000000001', 'Youssef El Bezry', 'Child', 'B+', 'Dr. Mona Kamal', 'https://placehold.co/100x100/F97316/FFFFFF?text=YE'),
('a0000001-0000-0000-0000-000000000001', 'Youssef Awaad', 'Child', 'O-', 'Dr. Mona Kamal', 'https://placehold.co/100x100/EC4899/FFFFFF?text=YA');

-- REPORTS
INSERT INTO reports (id, patient_id, title, report_date, doctor_name, location, symptoms, diagnosis, color_class, text_color_class) VALUES
('c0000001-0000-0000-0000-000000000001', 'a0000001-0000-0000-0000-000000000001', 'Routine Cardiology Checkup', '2023-11-15', 'Dr. Abdel-Fattah Ahmed (Cardiologist)', 'City Hospital', 'Mild shortness of breath during heavy exertion.', 'Stable Angina Pectoris. Well-managed.', 'bg-purple-100', 'text-purple-800'),
('c0000001-0000-0000-0000-000000000002', 'a0000001-0000-0000-0000-000000000001', 'Annual Physical Exam', '2023-09-01', 'Dr. Hussein Ahmed (General Practitioner)', 'Northside Clinic', 'Fatigue, minor seasonal allergies.', 'Viral rhinitis. All vitals normal.', 'bg-teal-100', 'text-teal-800');

INSERT INTO report_medications (report_id, medication_info) VALUES
('c0000001-0000-0000-0000-000000000001', 'Lisinopril (10mg) - Continue'),
('c0000001-0000-0000-0000-000000000001', 'Aspirin (81mg) - Continue'),
('c0000001-0000-0000-0000-000000000002', 'Multivitamin - Start Daily'),
('c0000001-0000-0000-0000-000000000002', 'Zyrtec (as needed)');

-- NOTIFICATIONS
INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class) VALUES
('a0000001-0000-0000-0000-000000000001', 'alert', 'Alert', 'Amoxicillin stock is critical. Refill immediately!', 'alert-triangle', 'text-red-600', 'bg-red-50'),
('a0000001-0000-0000-0000-000000000001', 'appointment', 'Appointment', 'Dr. Abdel-Fattah Appointment confirmed for 10:30 AM.', 'Check', 'text-purple-600', 'bg-purple-50'),
('a0000001-0000-0000-0000-000000000001', 'update', 'Update', 'Blood Panel Lab Results are now available.', 'clipboard-list', 'text-indigo-600', 'bg-indigo-50'),
('a0000001-0000-0000-0000-000000000001', 'medication', 'Medication', 'Multivitamin dose at 12:00 PM is coming up.', 'Pill', 'text-orange-600', 'bg-orange-50');

-- SCHEDULE ITEMS
INSERT INTO schedule_items (patient_id, item_date, item_time, item_type, title, detail, notes, is_completed, icon_name, color_class, text_color_class) VALUES
('a0000001-0000-0000-0000-000000000001', CURRENT_DATE, '08:00', 'medication', 'Lisinopril (10mg)', 'Take with water', 'Refill due next week.', true, 'Pill', 'bg-cyan-100', 'text-cyan-800'),
('a0000001-0000-0000-0000-000000000001', CURRENT_DATE, '10:30', 'appointment', 'Dr. Abdel-Fattah Ahmed', 'Cardiology Checkup · Room 204', 'Bring blood pressure logs.', false, 'Stethoscope', 'bg-purple-100', 'text-purple-800'),
('a0000001-0000-0000-0000-000000000001', CURRENT_DATE, '13:00', 'reminder', 'Multivitamin', '1 Tablet with lunch', 'Low stock - order refill!', false, 'Pill', 'bg-orange-100', 'text-orange-800'),
('a0000001-0000-0000-0000-000000000001', CURRENT_DATE, '16:00', 'test', 'MRI Scan', 'City Hospital · Radiology Dept', 'Arrive 30 mins early.', false, 'TestTube', 'bg-indigo-100', 'text-indigo-800'),
('a0000001-0000-0000-0000-000000000001', CURRENT_DATE, '20:00', 'medication', 'Amoxicillin (500mg)', 'Before bed', 'Complete the full 7-day course.', false, 'Pill', 'bg-red-100', 'text-red-800');

-- SUBSCRIPTIONS
INSERT INTO subscriptions (user_id, tier, is_active, features, monthly_price) VALUES
('a0000001-0000-0000-0000-000000000002', 'basic', true, '{"receive_requests": true}', 0),
('a0000001-0000-0000-0000-000000000007', 'basic', true, '{"receive_orders": true}', 0),
('a0000001-0000-0000-0000-000000000009', 'premium', true, '{"full_crm": true, "departments": true, "staff_mgmt": true}', 49.99);
