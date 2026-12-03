/*
 * =========================================================
 * 🚀 MyHealthDB  - Final Production Schema

 * =========================================================
*/

-- =======================================
-- 🔧 EXTENSIONS
-- =======================================
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- =======================================
-- 🧱 1. CORE TABLES
-- =======================================

-- TABLE: specializations
CREATE TABLE IF NOT EXISTS specializations (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT
);

-- TABLE: users
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name TEXT NOT NULL,
    email TEXT,
    phone TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    role TEXT CHECK (role IN ('patient', 'doctor', 'admin')) NOT NULL,
    specialization_id INT REFERENCES specializations(id),
    date_of_birth DATE,
    is_active BOOLEAN DEFAULT TRUE,
    is_deleted BOOLEAN DEFAULT FALSE,
    email_encrypted BYTEA,
    phone_encrypted BYTEA,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Constraints for users
ALTER TABLE users
ADD CONSTRAINT check_patient_no_specialization
CHECK (
    role != 'patient'
    OR specialization_id IS NULL
);

ALTER TABLE users
ADD CONSTRAINT check_doctor_specialization
CHECK (
    role != 'doctor'
    OR specialization_id IS NOT NULL
);

ALTER TABLE users
ADD CONSTRAINT check_password_is_hashed
CHECK (
    password_hash LIKE '$2%' 
    OR password_hash LIKE '$argon2%'
);

-- Unique email (nullable)
ALTER TABLE users DROP CONSTRAINT IF EXISTS users_email_key;
CREATE UNIQUE INDEX idx_users_email_unique 
ON users(email) WHERE email IS NOT NULL;

-- =======================================
-- TABLE: appointments (FIXED)
-- =======================================
DROP TABLE IF EXISTS appointments CASCADE;

CREATE TABLE appointments (
    id SERIAL PRIMARY KEY,
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    appointment_time TIMESTAMP NOT NULL,
    duration_minutes INT NOT NULL DEFAULT 30,
    status TEXT NOT NULL DEFAULT 'scheduled' 
        CHECK (status IN ('scheduled', 'completed', 'cancelled')),
    notes TEXT,
    is_deleted BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    
    CONSTRAINT chk_patient_doctor_not_same 
    CHECK (patient_id <> doctor_id)
);

-- ✅ FIXED: EXCLUDE constraint بعد إنشاء الجدول
ALTER TABLE appointments
ADD CONSTRAINT no_double_booking
EXCLUDE USING gist (
    doctor_id WITH =,
    tsrange(
        appointment_time,
        appointment_time + (duration_minutes * INTERVAL '1 minute')
    ) WITH &&
)
WHERE (status = 'scheduled' AND is_deleted = FALSE);

-- Indexes for appointments
CREATE INDEX idx_appointments_doctor ON appointments(doctor_id);
CREATE INDEX idx_appointments_patient ON appointments(patient_id);
CREATE INDEX idx_appointments_time ON appointments(appointment_time);
CREATE INDEX idx_appointments_status_time ON appointments(status, appointment_time);

-- ✅ NEW: Composite index للبحث الشائع
CREATE INDEX idx_appointments_doctor_status_time 
ON appointments(doctor_id, status, appointment_time DESC)
WHERE is_deleted = FALSE;

-- =======================================
-- TABLE: medical_records
-- =======================================
CREATE TABLE IF NOT EXISTS medical_records (
    id SERIAL PRIMARY KEY,
    patient_id UUID REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID REFERENCES users(id) ON DELETE SET NULL,
    record_type TEXT CHECK (record_type IN ('diagnosis', 'prescription', 'test')),
    diagnosis TEXT, 
    notes TEXT,     
    is_deleted BOOLEAN DEFAULT FALSE,
    diagnosis_encrypted BYTEA,
    notes_encrypted BYTEA,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Indexes
CREATE INDEX idx_records_patient_id ON medical_records(patient_id);
CREATE INDEX idx_records_doctor_id ON medical_records(doctor_id);
CREATE INDEX idx_medical_records_record_type ON medical_records(record_type);

-- ✅ NEW: Composite index
CREATE INDEX idx_records_patient_doctor 
ON medical_records(patient_id, doctor_id, created_at DESC)
WHERE is_deleted = FALSE;

-- =======================================
-- TABLE: medications
-- =======================================
CREATE TABLE IF NOT EXISTS medications (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT,
    dosage TEXT,
    side_effects TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

-- =======================================
-- TABLE: record_medications (many-to-many)
-- =======================================
CREATE TABLE IF NOT EXISTS record_medications (
    record_id INT REFERENCES medical_records(id) ON DELETE CASCADE,
    medication_id INT REFERENCES medications(id) ON DELETE CASCADE,
    dosage TEXT,
    duration_days INT,
    PRIMARY KEY (record_id, medication_id)
);

-- =======================================
-- TABLE: notifications
-- =======================================
CREATE TABLE IF NOT EXISTS notifications (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    message TEXT NOT NULL,
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_notifications_user_unread 
ON notifications(user_id, is_read) 
WHERE is_read = FALSE;

-- =======================================
-- TABLE: device_tokens (Push Notifications)
-- =======================================
CREATE TABLE IF NOT EXISTS device_tokens (
    id SERIAL PRIMARY KEY,
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    token TEXT NOT NULL,
    platform TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

-- =======================================
-- TABLE: files
-- =======================================
CREATE TABLE IF NOT EXISTS files (
    id SERIAL PRIMARY KEY,
    record_id INT REFERENCES medical_records(id) ON DELETE CASCADE,
    file_url TEXT NOT NULL,
    file_type TEXT CHECK (file_type IN ('PDF', 'JPG', 'PNG', 'DICOM')),
    uploaded_at TIMESTAMP DEFAULT NOW()
);

-- =======================================
-- TABLE: doctor_availability
-- =======================================
CREATE TABLE IF NOT EXISTS doctor_availability (
    id SERIAL PRIMARY KEY,
    doctor_id UUID REFERENCES users(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    created_at TIMESTAMP DEFAULT NOW(),
    CONSTRAINT unique_doctor_day UNIQUE (doctor_id, day_of_week),
    CONSTRAINT check_time_valid CHECK (start_time < end_time)
);

-- =======================================
-- TABLE: wearable_devices
-- =======================================
CREATE TABLE IF NOT EXISTS wearable_devices (
    id SERIAL PRIMARY KEY,
    patient_id UUID REFERENCES users(id) ON DELETE CASCADE,
    device_name TEXT,
    device_type TEXT,
    registered_at TIMESTAMP DEFAULT NOW()
);

-- =======================================
-- TABLE: device_sync_logs
-- =======================================
CREATE TABLE IF NOT EXISTS device_sync_logs (
    id SERIAL PRIMARY KEY,
    device_id INT REFERENCES wearable_devices(id) ON DELETE CASCADE,
    sync_time TIMESTAMP DEFAULT NOW(),
    status TEXT CHECK (status IN ('success','failed')),
    error_message TEXT
);

-- =======================================
-- TABLE: vital_readings
-- =======================================
CREATE TABLE IF NOT EXISTS vital_readings (
    id SERIAL PRIMARY KEY,
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_id INT REFERENCES wearable_devices(id) ON DELETE CASCADE,
    heart_rate INT,
    blood_pressure TEXT,
    temperature FLOAT,
    model_version TEXT,
    anomaly_flag BOOLEAN DEFAULT FALSE,
    risk_score FLOAT,
    recorded_at TIMESTAMP DEFAULT NOW()
);

-- Indexes
CREATE INDEX idx_vitals_recent ON vital_readings(patient_id, recorded_at DESC);
CREATE INDEX idx_vitals_device ON vital_readings(device_id);

-- =======================================
-- TABLE: ai_predictions
-- =======================================
CREATE TABLE IF NOT EXISTS ai_predictions (
    id SERIAL PRIMARY KEY,
    patient_id UUID REFERENCES users(id) ON DELETE CASCADE,
    prediction_type TEXT,
    result JSONB,
    confidence FLOAT CHECK (confidence >= 0 AND confidence <= 1),
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_ai_patient ON ai_predictions(patient_id);

-- =======================================
-- TABLE: hospitals
-- =======================================
CREATE TABLE IF NOT EXISTS hospitals (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    location TEXT,
    available_beds INT DEFAULT 0,
    contact_number TEXT
);

-- =======================================
-- TABLE: emergency_events
-- =======================================
CREATE TABLE IF NOT EXISTS emergency_events (
    id SERIAL PRIMARY KEY,
    patient_id UUID REFERENCES users(id) ON DELETE CASCADE,
    prediction_id INT REFERENCES ai_predictions(id),
    hospital_id INT REFERENCES hospitals(id),
    event_time TIMESTAMP DEFAULT NOW(),
    severity_level TEXT CHECK (severity_level IN ('low','medium','high','critical')),
    resolved_at TIMESTAMP,
    status TEXT NOT NULL DEFAULT 'active' 
        CHECK (status IN ('active','resolved','cancelled')),
    
    CONSTRAINT check_resolved_time
    CHECK (
        (status = 'resolved' AND resolved_at IS NOT NULL)
        OR (status != 'resolved')
    )
);

CREATE INDEX idx_emergency_patient ON emergency_events(patient_id);

-- =======================================
-- TABLE: api_rate_limits
-- =======================================
CREATE TABLE IF NOT EXISTS api_rate_limits (
    id SERIAL PRIMARY KEY,
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    request_count INT DEFAULT 0,
    last_request TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_rate_limits_user 
ON api_rate_limits(user_id, last_request DESC);


-- =======================================
-- TABLE: patient_profiles
-- =======================================
CREATE TABLE IF NOT EXISTS patient_profiles (
    id                  SERIAL          PRIMARY KEY,
    patient_id          UUID            NOT NULL UNIQUE 
                                        REFERENCES users(id) ON DELETE CASCADE,

    -- ✅ البيانات الجسدية
    height_cm           FLOAT           CHECK (height_cm > 0 AND height_cm < 300),
    weight_kg           FLOAT           CHECK (weight_kg > 0 AND weight_kg < 700),
    blood_type          VARCHAR(5)      CHECK (blood_type IN (
                                            'A+','A-','B+','B-',
                                            'AB+','AB-','O+','O-'
                                        )),
    gender              VARCHAR(10)     CHECK (gender IN ('male','female')),

    -- ✅ المعلومات المهنية
    occupation          TEXT,
    marital_status      VARCHAR(20)     CHECK (marital_status IN (
                                            'single','married',
                                            'divorced','widowed'
                                        )),
    
    -- ✅ الأمراض المزمنة
    chronic_diseases    TEXT[],
    -- مثال: ARRAY['diabetes','hypertension','asthma']

    -- ✅ الحساسية
    allergies           TEXT[],
    -- مثال: ARRAY['penicillin','peanuts','dust']

    -- ✅ الأدوية الحالية
    current_medications TEXT[],

    -- ✅ بيانات الطوارئ
    emergency_contact_name      TEXT,
    emergency_contact_phone     TEXT,
    emergency_contact_relation  TEXT,

    -- ✅ تأمين
    insurance_provider  TEXT,
    insurance_number    TEXT,

    -- ✅ ملاحظات إضافية
    notes               TEXT,

    -- ✅ Encryption للبيانات الحساسة
    chronic_diseases_encrypted  BYTEA,
    allergies_encrypted         BYTEA,
    notes_encrypted             BYTEA,

    created_at          TIMESTAMP       DEFAULT NOW(),
    updated_at          TIMESTAMP       DEFAULT NOW()
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_patient_profiles_patient_id
    ON patient_profiles(patient_id);

CREATE INDEX IF NOT EXISTS idx_patient_profiles_blood_type
    ON patient_profiles(blood_type);

-- Comment
COMMENT ON TABLE patient_profiles 
    IS 'بيانات المريض الكاملة - الطول والوزن وفصيل الدم والأمراض المزمنة';
COMMENT ON COLUMN patient_profiles.chronic_diseases 
    IS 'قائمة الأمراض المزمنة مثال: ARRAY[diabetes, hypertension]';
COMMENT ON COLUMN patient_profiles.allergies 
    IS 'قائمة الحساسيات مثال: ARRAY[penicillin, peanuts]';

    



-- =======================================
-- TABLE: doctor_profiles
-- =======================================
CREATE TABLE IF NOT EXISTS doctor_profiles (
    id SERIAL PRIMARY KEY,
    doctor_id UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    date_of_birth DATE,
    clinic_location TEXT,
    clinic_address TEXT,
    clinic_phone TEXT,
    consultation_fee DECIMAL(10,2),
    years_of_experience INT DEFAULT 0,
    bio TEXT,
    profile_image_url TEXT,
    languages TEXT[],
    education JSONB,
    license_number TEXT UNIQUE,
    license_expiry DATE,
    is_verified BOOLEAN DEFAULT FALSE,
    is_featured BOOLEAN DEFAULT FALSE,
    is_accepting_patients BOOLEAN DEFAULT TRUE,
    total_reviews INT DEFAULT 0,
    average_rating FLOAT DEFAULT 0 CHECK (average_rating BETWEEN 0 AND 5),
    total_appointments INT DEFAULT 0,
    added_by UUID REFERENCES users(id) ON DELETE SET NULL,
    last_updated_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- =======================================
-- TABLE: doctor_certificates
-- =======================================
CREATE TABLE IF NOT EXISTS doctor_certificates (
    id SERIAL PRIMARY KEY,
    doctor_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    institution TEXT NOT NULL,
    year_obtained INT,
    certificate_url TEXT,
    is_verified BOOLEAN DEFAULT FALSE,
    added_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

-- =======================================
-- TABLE: doctor_reviews
-- =======================================
CREATE TABLE IF NOT EXISTS doctor_reviews (
    id SERIAL PRIMARY KEY,
    doctor_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    appointment_id INT REFERENCES appointments(id) ON DELETE SET NULL,
    rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment TEXT,
    is_anonymous BOOLEAN DEFAULT FALSE,
    is_visible BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT NOW(),
    
    CONSTRAINT unique_review_per_appointment
        UNIQUE (patient_id, appointment_id)
);

-- =======================================
-- TABLE: chat_sessions
-- =======================================
CREATE TABLE IF NOT EXISTS chat_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title TEXT,
    model_used TEXT,
    is_archived BOOLEAN DEFAULT FALSE,
    is_deleted BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    last_message_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_chat_sessions_user
ON chat_sessions(user_id, last_message_at DESC);

CREATE INDEX idx_chat_sessions_active
ON chat_sessions(user_id, is_deleted)
WHERE is_deleted = FALSE;

-- =======================================
-- TABLE: chat_messages
-- =======================================
CREATE TABLE IF NOT EXISTS chat_messages (
    id BIGSERIAL PRIMARY KEY,
    session_id UUID NOT NULL REFERENCES chat_sessions(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role TEXT NOT NULL CHECK (role IN ('user', 'assistant', 'system')),
    content TEXT,
    content_encrypted BYTEA,
    tokens_used INT,
    model_version TEXT,
    is_deleted BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW(),
    
    CONSTRAINT chk_message_content
    CHECK (content IS NOT NULL OR content_encrypted IS NOT NULL)
);

CREATE INDEX idx_chat_messages_session
ON chat_messages(session_id, created_at ASC);

CREATE INDEX idx_chat_messages_user
ON chat_messages(user_id, created_at DESC);

-- =======================================
-- TABLE: ai_medical_analysis
-- =======================================
CREATE TABLE IF NOT EXISTS ai_medical_analysis (
    id BIGSERIAL PRIMARY KEY,
    patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID REFERENCES users(id) ON DELETE SET NULL,
    record_id INT REFERENCES medical_records(id) ON DELETE SET NULL,
    vital_reading_id INT REFERENCES vital_readings(id) ON DELETE SET NULL,
    chat_session_id UUID REFERENCES chat_sessions(id) ON DELETE SET NULL,
    analysis_type TEXT NOT NULL CHECK (analysis_type IN (
        'medical_record_review',
        'vital_signs_analysis',
        'symptom_check',
        'drug_interaction',
        'risk_assessment',
        'follow_up_suggestion',
        'chatbot_summary'
    )),
    summary TEXT,
    summary_encrypted BYTEA,
    details JSONB,
    recommendations JSONB,
    risk_level TEXT CHECK (risk_level IN ('low', 'medium', 'high', 'critical')),
    confidence_score FLOAT CHECK (confidence_score BETWEEN 0 AND 1),
    model_name TEXT,
    model_version TEXT,
    tokens_used INT,
    status TEXT NOT NULL DEFAULT 'pending' 
        CHECK (status IN ('pending', 'completed', 'reviewed', 'dismissed')),
    reviewed_by UUID REFERENCES users(id) ON DELETE SET NULL,
    reviewed_at TIMESTAMP,
    doctor_notes TEXT,
    is_deleted BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    
    CONSTRAINT chk_analysis_source
    CHECK (
        record_id IS NOT NULL
        OR vital_reading_id IS NOT NULL
        OR chat_session_id IS NOT NULL
    )
);

-- Indexes
CREATE INDEX idx_ai_analysis_patient
ON ai_medical_analysis(patient_id, created_at DESC);

CREATE INDEX idx_ai_analysis_doctor
ON ai_medical_analysis(doctor_id, status);

CREATE INDEX idx_ai_analysis_status
ON ai_medical_analysis(status)
WHERE status = 'pending';

CREATE INDEX idx_ai_analysis_risk
ON ai_medical_analysis(risk_level, created_at DESC);

-- =======================================
-- TABLE: ai_analysis_history
-- =======================================
CREATE TABLE IF NOT EXISTS ai_analysis_history (
    id BIGSERIAL PRIMARY KEY,
    analysis_id BIGINT NOT NULL REFERENCES ai_medical_analysis(id) ON DELETE CASCADE,
    changed_by UUID REFERENCES users(id) ON DELETE SET NULL,
    old_status TEXT,
    new_status TEXT,
    old_risk TEXT,
    new_risk TEXT,
    note TEXT,
    changed_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_analysis_history
ON ai_analysis_history(analysis_id, changed_at DESC);

-- =======================================
-- 📱 2. SYSTEM SETTINGS
-- =======================================
CREATE TABLE IF NOT EXISTS system_settings (
    key TEXT PRIMARY KEY,
    value TEXT,
    updated_at TIMESTAMP DEFAULT NOW()
);

INSERT INTO system_settings (key, value)
VALUES
    ('min_app_version_patient', '1.0.0'),
    ('min_app_version_doctor', '1.0.0'),
    ('update_link_android', 'https://play.google.com/store/apps/details?id=com.example.app'),
    ('update_link_ios', 'https://apps.apple.com/app/id123456'),
    ('maintenance_mode_enabled', 'false'),
    ('maintenance_message_ar', 'النظام في وضع الصيانة حاليًا لتحسينات هامة. سنعود قريبًا.'),
    ('maintenance_message_en', 'The system is currently under maintenance for critical updates. We will be back shortly.'),
    ('telemedicine_enabled', 'true'),
    ('online_payment_enabled', 'true'),
    ('guest_registration_enabled', 'false'),
    ('session_timeout_minutes', '60'),
    ('encryption_algorithm', 'AES-256'),
    ('security_level', 'high')
ON CONFLICT (key) DO UPDATE
SET value = EXCLUDED.value, updated_at = NOW();

-- =======================================
-- 🕵️ 3. AUDIT LOGS (Partitioned)
-- =======================================

-- Create partitioned table
CREATE TABLE IF NOT EXISTS audit_logs_all (
    id BIGSERIAL NOT NULL,
    table_name TEXT NOT NULL,
    operation TEXT NOT NULL,
    changed_by UUID,
    changed_at TIMESTAMP NOT NULL DEFAULT NOW(),
    row_data JSONB
) PARTITION BY RANGE (changed_at);

ALTER TABLE audit_logs_all ADD PRIMARY KEY (id, changed_at);

-- ✅ NEW: Additional indexes for audit
CREATE INDEX idx_audit_logs_time 
ON audit_logs_all(changed_at);

CREATE INDEX idx_audit_logs_user_time 
ON audit_logs_all(changed_by, changed_at DESC);

CREATE INDEX idx_audit_logs_table 
ON audit_logs_all(table_name);

-- Create current month partition
DO $$
DECLARE
    partition_name TEXT;
    start_date DATE;
    end_date DATE;
BEGIN
    partition_name := 'audit_logs_all_' || to_char(NOW(), 'YYYY_MM');
    start_date := date_trunc('month', NOW())::date;
    end_date := (start_date + interval '1 month')::date;

    EXECUTE format('
        CREATE TABLE IF NOT EXISTS %I PARTITION OF audit_logs_all
        FOR VALUES FROM (%L) TO (%L);
    ', partition_name, start_date, end_date);
END$$;

-- Auto-create partition function
CREATE OR REPLACE FUNCTION create_monthly_audit_all_partition()
RETURNS TRIGGER AS $$
DECLARE
    partition_name TEXT;
    start_date DATE;
    end_date DATE;
BEGIN
    partition_name := 'audit_logs_all_' || to_char(NEW.changed_at, 'YYYY_MM');
    start_date := date_trunc('month', NEW.changed_at)::date;
    end_date := (start_date + interval '1 month')::date;

    PERFORM pg_advisory_xact_lock(hashtext(partition_name));

    EXECUTE format('
        CREATE TABLE IF NOT EXISTS %I 
        PARTITION OF audit_logs_all
        FOR VALUES FROM (%L) TO (%L);
    ', partition_name, start_date, end_date);

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_create_audit_all_partition
BEFORE INSERT ON audit_logs_all
FOR EACH ROW
EXECUTE FUNCTION create_monthly_audit_all_partition();

-- Audit function
CREATE OR REPLACE FUNCTION full_audit() RETURNS TRIGGER AS $$
DECLARE
    v_user_id UUID;
BEGIN
    BEGIN
        SELECT NULLIF(current_setting('app.current_user_id', true), '')::uuid
        INTO v_user_id;
    EXCEPTION WHEN OTHERS THEN
        v_user_id := NULL;
    END;

    INSERT INTO audit_logs_all (table_name, operation, changed_by, row_data)
    VALUES (
        TG_TABLE_NAME,
        TG_OP,
        v_user_id,
        CASE WHEN TG_OP = 'DELETE' THEN row_to_json(OLD) ELSE row_to_json(NEW) END
    );
    
    IF (TG_OP = 'DELETE') THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Attach audit triggers
CREATE TRIGGER trg_audit_users_full
AFTER INSERT OR UPDATE OR DELETE ON users
FOR EACH ROW EXECUTE FUNCTION full_audit();

CREATE TRIGGER trg_audit_records_full
AFTER INSERT OR UPDATE OR DELETE ON medical_records
FOR EACH ROW EXECUTE FUNCTION full_audit();

CREATE TRIGGER trg_audit_system_settings_full
AFTER INSERT OR UPDATE OR DELETE ON system_settings
FOR EACH ROW EXECUTE FUNCTION full_audit();

CREATE TRIGGER trg_audit_appointments
AFTER INSERT OR UPDATE OR DELETE ON appointments
FOR EACH ROW EXECUTE FUNCTION full_audit();

-- =======================================
-- 🧰 4. TRIGGERS & FUNCTIONS
-- =======================================

-- 4.1 Auto update timestamp
CREATE OR REPLACE FUNCTION update_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_users
BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_update_records
BEFORE UPDATE ON medical_records
FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_update_appointments
BEFORE UPDATE ON appointments
FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_update_doctor_profiles
BEFORE UPDATE ON doctor_profiles
FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_update_ai_analysis
BEFORE UPDATE ON ai_medical_analysis
FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_update_chat_sessions
BEFORE UPDATE ON chat_sessions
FOR EACH ROW EXECUTE FUNCTION update_timestamp();


-- Encrypt بيانات المريض الحساسة
CREATE OR REPLACE FUNCTION encrypt_patient_profile_data()
RETURNS TRIGGER AS $$
DECLARE
    v_key TEXT;
BEGIN
    BEGIN
        v_key := current_setting('app.encryption_key', true);
    EXCEPTION WHEN OTHERS THEN
        v_key := NULL;
    END;

    IF v_key IS NULL OR v_key = '' THEN
        RETURN NEW;
    END IF;

    -- Encrypt chronic_diseases
    IF NEW.chronic_diseases IS NOT NULL THEN
        NEW.chronic_diseases_encrypted := pgp_sym_encrypt(
            array_to_string(NEW.chronic_diseases, ','),
            v_key,
            'cipher-algo=aes256'
        );
        NEW.chronic_diseases := NULL;
    END IF;

    -- Encrypt allergies
    IF NEW.allergies IS NOT NULL THEN
        NEW.allergies_encrypted := pgp_sym_encrypt(
            array_to_string(NEW.allergies, ','),
            v_key,
            'cipher-algo=aes256'
        );
        NEW.allergies := NULL;
    END IF;

    -- Encrypt notes
    IF NEW.notes IS NOT NULL THEN
        NEW.notes_encrypted := pgp_sym_encrypt(
            NEW.notes,
            v_key,
            'cipher-algo=aes256'
        );
        NEW.notes := NULL;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER trg_encrypt_patient_profile
    BEFORE INSERT OR UPDATE ON patient_profiles
    FOR EACH ROW EXECUTE FUNCTION encrypt_patient_profile_data();

-- Auto update timestamp
CREATE TRIGGER trg_update_patient_profiles
    BEFORE UPDATE ON patient_profiles
    FOR EACH ROW EXECUTE FUNCTION update_timestamp();

-- 4.2 Encrypt medical data
CREATE OR REPLACE FUNCTION encrypt_medical_data()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.diagnosis IS NOT NULL THEN
        NEW.diagnosis_encrypted := pgp_sym_encrypt(
            NEW.diagnosis, 
            current_setting('app.encryption_key'),
            'cipher-algo=aes256'
        );
        NEW.diagnosis := NULL;
    END IF;

    IF NEW.notes IS NOT NULL THEN
        NEW.notes_encrypted := pgp_sym_encrypt(
            NEW.notes, 
            current_setting('app.encryption_key'),
            'cipher-algo=aes256'
        );
        NEW.notes := NULL;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_encrypt_medical_data
BEFORE INSERT OR UPDATE ON medical_records
FOR EACH ROW EXECUTE FUNCTION encrypt_medical_data();

-- 4.3 Encrypt user sensitive data
CREATE OR REPLACE FUNCTION encrypt_user_sensitive_data()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.email IS NOT NULL THEN
        NEW.email_encrypted := pgp_sym_encrypt(
            NEW.email, 
            current_setting('app.encryption_key')
        );
    END IF;

    IF NEW.phone IS NOT NULL THEN
        NEW.phone_encrypted := pgp_sym_encrypt(
            NEW.phone, 
            current_setting('app.encryption_key')
        );
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_encrypt_user_data
BEFORE INSERT OR UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION encrypt_user_sensitive_data();

-- 4.4 Validate appointment time
CREATE OR REPLACE FUNCTION validate_appointment_time()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.appointment_time IS DISTINCT FROM OLD.appointment_time THEN
        IF NEW.appointment_time < NOW() THEN
            RAISE EXCEPTION 'Appointment time cannot be in the past';
        END IF;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NEW.appointment_time < NOW() THEN
            RAISE EXCEPTION 'Appointment time cannot be in the past';
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validate_appointment_time
BEFORE INSERT OR UPDATE ON appointments
FOR EACH ROW EXECUTE FUNCTION validate_appointment_time();

-- 4.5 Check doctor availability
CREATE OR REPLACE FUNCTION check_doctor_availability()
RETURNS TRIGGER AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM users
        WHERE id = NEW.doctor_id AND role = 'doctor'
    ) THEN
        RAISE EXCEPTION 'User is not a doctor';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_check_doctor_availability
BEFORE INSERT OR UPDATE ON doctor_availability
FOR EACH ROW EXECUTE FUNCTION check_doctor_availability();

-- 4.6 Track profile editor
CREATE OR REPLACE FUNCTION track_profile_editor()
RETURNS TRIGGER AS $$
BEGIN
    NEW.last_updated_by := NULLIF(
        current_setting('app.current_user_id', true), ''
    )::uuid;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_track_profile_editor
BEFORE UPDATE ON doctor_profiles
FOR EACH ROW EXECUTE FUNCTION track_profile_editor();

-- 4.7 Update doctor rating
CREATE OR REPLACE FUNCTION update_doctor_rating()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE doctor_profiles
    SET
        average_rating = (
            SELECT COALESCE(ROUND(AVG(rating)::numeric, 1), 0)
            FROM doctor_reviews
            WHERE doctor_id = NEW.doctor_id AND is_visible = TRUE
        ),
        total_reviews = (
            SELECT COUNT(*)
            FROM doctor_reviews
            WHERE doctor_id = NEW.doctor_id AND is_visible = TRUE
        ),
        updated_at = NOW()
    WHERE doctor_id = NEW.doctor_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_rating
AFTER INSERT OR UPDATE ON doctor_reviews
FOR EACH ROW EXECUTE FUNCTION update_doctor_rating();

-- 4.8 Update total appointments
CREATE OR REPLACE FUNCTION update_total_appointments()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE doctor_profiles
    SET
        total_appointments = (
            SELECT COUNT(*)
            FROM appointments
            WHERE doctor_id = NEW.doctor_id AND status = 'completed'
        ),
        updated_at = NOW()
    WHERE doctor_id = NEW.doctor_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_total_appointments
AFTER UPDATE ON appointments
FOR EACH ROW
WHEN (NEW.status = 'completed')
EXECUTE FUNCTION update_total_appointments();

-- 4.9 Validate review
CREATE OR REPLACE FUNCTION validate_review()
RETURNS TRIGGER AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM appointments
        WHERE id = NEW.appointment_id
          AND patient_id = NEW.patient_id
          AND doctor_id = NEW.doctor_id
          AND status = 'completed'
    ) THEN
        RAISE EXCEPTION 'لازم تكمل الكشف الأول عشان تقيّم';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validate_review
BEFORE INSERT ON doctor_reviews
FOR EACH ROW EXECUTE FUNCTION validate_review();

-- 4.10 Encrypt analysis summary
CREATE OR REPLACE FUNCTION encrypt_analysis_summary()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.summary IS NOT NULL THEN
        NEW.summary_encrypted := pgp_sym_encrypt(
            NEW.summary,
            current_setting('app.encryption_key'),
            'cipher-algo=aes256'
        );
        NEW.summary := NULL;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_encrypt_analysis
BEFORE INSERT OR UPDATE ON ai_medical_analysis
FOR EACH ROW EXECUTE FUNCTION encrypt_analysis_summary();

-- 4.11 Log analysis changes
CREATE OR REPLACE FUNCTION log_analysis_changes()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status
    OR OLD.risk_level IS DISTINCT FROM NEW.risk_level
    THEN
        INSERT INTO ai_analysis_history (
            analysis_id, changed_by, old_status, new_status, old_risk, new_risk
        )
        VALUES (
            NEW.id,
            NULLIF(current_setting('app.current_user_id', true), '')::uuid,
            OLD.status, NEW.status, OLD.risk_level, NEW.risk_level
        );
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_log_analysis_changes
AFTER UPDATE ON ai_medical_analysis
FOR EACH ROW EXECUTE FUNCTION log_analysis_changes();

-- 4.12 Notify doctor new analysis
CREATE OR REPLACE FUNCTION notify_doctor_new_analysis()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.doctor_id IS NOT NULL
    AND NEW.risk_level IN ('high', 'critical')
    THEN
        INSERT INTO notifications (user_id, message)
        VALUES (
            NEW.doctor_id,
            '🚨 تحليل AI جديد يحتاج مراجعتك - مستوى الخطورة: ' || NEW.risk_level
        );
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_notify_doctor_analysis
AFTER INSERT ON ai_medical_analysis
FOR EACH ROW EXECUTE FUNCTION notify_doctor_new_analysis();

-- 4.13 Update session last message
CREATE OR REPLACE FUNCTION update_session_last_message()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE chat_sessions
    SET
        last_message_at = NOW(),
        updated_at = NOW()
    WHERE id = NEW.session_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_last_message
AFTER INSERT ON chat_messages
FOR EACH ROW EXECUTE FUNCTION update_session_last_message();

-- ✅ FIXED: Auto session title (يشتغل قبل التشفير)
CREATE OR REPLACE FUNCTION auto_set_session_title()
RETURNS TRIGGER AS $$
DECLARE
    v_title TEXT;
    v_content TEXT;
BEGIN
    IF EXISTS (
        SELECT 1 FROM chat_sessions
        WHERE id = NEW.session_id
          AND (title IS NULL OR title = '')
    ) AND NEW.role = 'user' THEN
        
        -- خد الـ content قبل التشفير
        IF NEW.content IS NOT NULL THEN
            v_content := NEW.content;
        ELSIF NEW.content_encrypted IS NOT NULL THEN
            v_content := pgp_sym_decrypt(
                NEW.content_encrypted,
                current_setting('app.encryption_key')
            )::text;
        END IF;

        v_title := LEFT(v_content, 50);

        UPDATE chat_sessions
        SET title = v_title
        WHERE id = NEW.session_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_auto_session_title ON chat_messages;
CREATE TRIGGER trg_auto_session_title
BEFORE INSERT ON chat_messages
FOR EACH ROW EXECUTE FUNCTION auto_set_session_title();

-- 4.14 Encrypt chat message (بعد auto_set_session_title)
CREATE OR REPLACE FUNCTION encrypt_chat_message()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.content IS NOT NULL THEN
        NEW.content_encrypted := pgp_sym_encrypt(
            NEW.content,
            current_setting('app.encryption_key'),
            'cipher-algo=aes256'
        );
        NEW.content := NULL;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_encrypt_chat_message
BEFORE INSERT OR UPDATE ON chat_messages
FOR EACH ROW EXECUTE FUNCTION encrypt_chat_message();

-- =======================================
-- ✅ NEW: 5. CLEANUP FUNCTIONS
-- =======================================

-- Cleanup deleted records
CREATE OR REPLACE FUNCTION cleanup_deleted_records(
    days_old INT DEFAULT 90
)
RETURNS TABLE(
    table_name TEXT,
    deleted_count BIGINT
) 
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_count BIGINT;
BEGIN
    -- Medical Records
    DELETE FROM medical_records
    WHERE is_deleted = TRUE
      AND updated_at < NOW() - (days_old || ' days')::INTERVAL;
    GET DIAGNOSTICS v_count = ROW_COUNT;
    RETURN QUERY SELECT 'medical_records'::TEXT, v_count;

    -- Appointments
    DELETE FROM appointments
    WHERE is_deleted = TRUE
      AND updated_at < NOW() - (days_old || ' days')::INTERVAL;
    GET DIAGNOSTICS v_count = ROW_COUNT;
    RETURN QUERY SELECT 'appointments'::TEXT, v_count;

    -- Chat Sessions
    DELETE FROM chat_sessions
    WHERE is_deleted = TRUE
      AND updated_at < NOW() - (days_old || ' days')::INTERVAL;
    GET DIAGNOSTICS v_count = ROW_COUNT;
    RETURN QUERY SELECT 'chat_sessions'::TEXT, v_count;

    -- AI Analysis
    DELETE FROM ai_medical_analysis
    WHERE is_deleted = TRUE
      AND updated_at < NOW() - (days_old || ' days')::INTERVAL;
    GET DIAGNOSTICS v_count = ROW_COUNT;
    RETURN QUERY SELECT 'ai_medical_analysis'::TEXT, v_count;
END;
$$;

-- Cleanup old audit partitions
CREATE OR REPLACE FUNCTION cleanup_old_audit_partitions(
    months_to_keep INT DEFAULT 12
)
RETURNS TABLE(
    partition_name TEXT,
    dropped BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_partition RECORD;
    v_cutoff_date DATE;
BEGIN
    v_cutoff_date := date_trunc('month', NOW() - (months_to_keep || ' months')::INTERVAL)::DATE;
    
    FOR v_partition IN
        SELECT tablename
        FROM pg_tables
        WHERE schemaname = 'public'
          AND tablename LIKE 'audit_logs_all_%'
          AND tablename != 'audit_logs_all'
    LOOP
        -- Extract date from partition name (audit_logs_all_2024_01)
        DECLARE
            v_partition_date DATE;
        BEGIN
            v_partition_date := to_date(
                substring(v_partition.tablename from '\d{4}_\d{2}$'),
                'YYYY_MM'
            );
            
            IF v_partition_date < v_cutoff_date THEN
                EXECUTE format('DROP TABLE IF EXISTS %I', v_partition.tablename);
                RETURN QUERY SELECT v_partition.tablename, TRUE;
            END IF;
        EXCEPTION WHEN OTHERS THEN
            CONTINUE;
        END;
    END LOOP;
END;
$$;

-- =======================================
-- 📊 6. VIEWS
-- =======================================

-- 6.1 User profile view
CREATE OR REPLACE VIEW v_user_profile AS
SELECT
    id, full_name, phone, date_of_birth
FROM users
WHERE 
    id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
    AND is_deleted = FALSE;

-- Update function for profile view
CREATE OR REPLACE FUNCTION update_user_profile()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE users
    SET
        full_name = NEW.full_name,
        phone = NEW.phone,
        date_of_birth = NEW.date_of_birth,
        updated_at = NOW()
    WHERE id = NULLIF(current_setting('app.current_user_id', true), '')::uuid;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_update_user_profile ON v_user_profile;
CREATE TRIGGER trg_update_user_profile
INSTEAD OF UPDATE ON v_user_profile
FOR EACH ROW EXECUTE FUNCTION update_user_profile();

-- 6.2 Doctors public view
CREATE OR REPLACE VIEW v_doctors_public AS
SELECT
    u.id,
    u.full_name,
    u.specialization_id,
    s.name AS specialization_name
FROM users u
LEFT JOIN specializations s ON s.id = u.specialization_id
WHERE
    u.role = 'doctor'
    AND u.is_active = TRUE
    AND u.is_deleted = FALSE;

-- 6.3 Doctor patients view
CREATE OR REPLACE VIEW v_doctor_patients AS
SELECT
    u.id,
    u.full_name,
    u.date_of_birth
FROM users u
WHERE
    u.role = 'patient'
    AND u.is_active = TRUE
    AND u.is_deleted = FALSE
    AND EXISTS (
        SELECT 1 FROM appointments a
        WHERE
            a.patient_id = u.id
            AND a.doctor_id = NULLIF(
                current_setting('app.current_user_id', true), ''
            )::uuid
    );

-- 6.4 Patient profile view
CREATE OR REPLACE VIEW v_patient_profile AS
SELECT
    id, full_name, date_of_birth, phone
FROM users
WHERE
    id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
    AND is_deleted = FALSE;

-- 6.5 Admin users view
CREATE OR REPLACE VIEW v_admin_users AS
SELECT
    id, full_name, email, phone, role, specialization_id,
    date_of_birth, is_active, is_deleted, created_at, updated_at
FROM users;

-- 6.6 Medical records decrypted
CREATE OR REPLACE VIEW v_medical_records_decrypted AS
SELECT
    id, patient_id, doctor_id, record_type,
    pgp_sym_decrypt(
        diagnosis_encrypted, 
        current_setting('app.encryption_key')
    )::text AS diagnosis,
    pgp_sym_decrypt(
        notes_encrypted, 
        current_setting('app.encryption_key')
    )::text AS notes,
    created_at, updated_at
FROM medical_records
WHERE
    patient_id = NULLIF(current_setting('app.current_user_id',true),'')::uuid
    OR doctor_id = NULLIF(current_setting('app.current_user_id',true),'')::uuid
    OR current_setting('app.current_user_role',true) = 'admin';

-- 6.7 Doctor booking profile
CREATE OR REPLACE VIEW v_doctor_booking_profile AS
SELECT
    u.id AS doctor_id,
    u.full_name AS doctor_name,
    s.name AS specialization,
    dp.date_of_birth,
    dp.clinic_location,
    dp.clinic_address,
    dp.clinic_phone,
    dp.consultation_fee,
    dp.years_of_experience,
    dp.bio,
    dp.profile_image_url,
    dp.languages,
    dp.is_verified,
    dp.is_accepting_patients,
    dp.average_rating,
    dp.total_reviews,
    dp.total_appointments,
    (
        SELECT json_agg(
            json_build_object(
                'title', dc.title,
                'institution', dc.institution,
                'year', dc.year_obtained
            )
        )
        FROM doctor_certificates dc
        WHERE dc.doctor_id = u.id AND dc.is_verified = TRUE
    ) AS certificates,
    (
        SELECT json_agg(reviews)
        FROM (
            SELECT
                dr.rating,
                dr.comment,
                dr.created_at,
                CASE
                    WHEN dr.is_anonymous = TRUE THEN 'مريض مجهول'
                    ELSE pu.full_name
                END AS patient_name
            FROM doctor_reviews dr
            JOIN users pu ON pu.id = dr.patient_id
            WHERE dr.doctor_id = u.id AND dr.is_visible = TRUE
            ORDER BY dr.created_at DESC
            LIMIT 5
        ) reviews
    ) AS latest_reviews,
    (
        SELECT json_agg(
            json_build_object(
                'day', da.day_of_week,
                'start', da.start_time,
                'end', da.end_time
            )
        )
        FROM doctor_availability da
        WHERE da.doctor_id = u.id
    ) AS available_days
FROM users u
JOIN doctor_profiles dp ON dp.doctor_id = u.id
LEFT JOIN specializations s ON s.id = u.specialization_id
WHERE
    u.role = 'doctor'
    AND u.is_active = TRUE
    AND u.is_deleted = FALSE
    AND dp.is_verified = TRUE;

-- 6.8 Admin doctor management
CREATE OR REPLACE VIEW v_admin_doctor_management AS
SELECT
    u.id AS doctor_id,
    u.full_name,
    u.email,
    u.phone,
    u.is_active,
    s.name AS specialization,
    dp.date_of_birth,
    dp.clinic_location,
    dp.consultation_fee,
    dp.years_of_experience,
    dp.license_number,
    dp.license_expiry,
    dp.is_verified,
    dp.is_featured,
    dp.is_accepting_patients,
    dp.average_rating,
    dp.total_reviews,
    dp.total_appointments,
    dp.added_by,
    dp.last_updated_by,
    dp.created_at,
    dp.updated_at
FROM users u
JOIN doctor_profiles dp ON dp.doctor_id = u.id
LEFT JOIN specializations s ON s.id = u.specialization_id
WHERE u.role = 'doctor';

-- 6.9 Doctor available slots
CREATE OR REPLACE VIEW v_doctor_available_slots AS
SELECT
    da.doctor_id,
    u.full_name AS doctor_name,
    s.name AS specialization_name,
    da.day_of_week,
    da.start_time,
    da.end_time,
    COUNT(a.id) AS booked_count
FROM doctor_availability da
JOIN users u ON u.id = da.doctor_id AND u.is_active = TRUE AND u.is_deleted = FALSE
LEFT JOIN specializations s ON s.id = u.specialization_id
LEFT JOIN appointments a 
    ON a.doctor_id = da.doctor_id
    AND a.status = 'scheduled'
    AND a.is_deleted = FALSE
    AND EXTRACT(DOW FROM a.appointment_time) = da.day_of_week
    AND a.appointment_time >= NOW()
GROUP BY
    da.doctor_id, u.full_name, s.name,
    da.day_of_week, da.start_time, da.end_time;

-- 6.10 Doctor booked times
CREATE OR REPLACE VIEW v_doctor_booked_times AS
SELECT
    a.doctor_id,
    u.full_name AS doctor_name,
    a.appointment_time AS booked_from,
    a.appointment_time + (a.duration_minutes * INTERVAL '1 minute') AS booked_until
FROM appointments a
JOIN users u ON u.id = a.doctor_id
WHERE
    a.status = 'scheduled'
    AND a.is_deleted = FALSE
    AND a.appointment_time >= NOW();

-- 6.11 Chat sessions view
CREATE OR REPLACE VIEW v_user_chat_sessions AS
SELECT
    cs.id AS session_id,
    cs.title,
    cs.model_used,
    cs.is_archived,
    cs.created_at,
    cs.last_message_at,
    COUNT(cm.id) AS message_count,
    MAX(cm.created_at) AS last_message_time
FROM chat_sessions cs
LEFT JOIN chat_messages cm 
    ON cm.session_id = cs.id AND cm.is_deleted = FALSE
WHERE
    cs.user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
    AND cs.is_deleted = FALSE
GROUP BY
    cs.id, cs.title, cs.model_used, cs.is_archived,
    cs.created_at, cs.last_message_at
ORDER BY cs.last_message_at DESC;

-- 6.12 Chat messages decrypted
CREATE OR REPLACE VIEW v_chat_messages_decrypted AS
SELECT
    cm.id,
    cm.session_id,
    cm.user_id,
    cm.role,
    pgp_sym_decrypt(
        cm.content_encrypted,
        current_setting('app.encryption_key')
    )::text AS content,
    cm.tokens_used,
    cm.model_version,
    cm.created_at
FROM chat_messages cm
JOIN chat_sessions cs ON cs.id = cm.session_id
WHERE
    cm.is_deleted = FALSE
    AND (
        cs.user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
        OR current_setting('app.current_user_role', true) = 'admin'
    )
ORDER BY cm.created_at ASC;

-- 6.13 Patient AI analysis
CREATE OR REPLACE VIEW v_patient_ai_analysis AS
SELECT
    a.id,
    a.patient_id,
    a.analysis_type,
    pgp_sym_decrypt(
        a.summary_encrypted,
        current_setting('app.encryption_key')
    )::text AS summary,
    a.details,
    a.recommendations,
    a.risk_level,
    a.confidence_score,
    a.status,
    a.model_name,
    a.created_at
FROM ai_medical_analysis a
WHERE
    a.is_deleted = FALSE
    AND a.patient_id = NULLIF(
        current_setting('app.current_user_id', true), ''
    )::uuid;

-- 6.14 Doctor pending analysis
CREATE OR REPLACE VIEW v_doctor_pending_analysis AS
SELECT
    a.id,
    a.patient_id,
    u.full_name AS patient_name,
    a.analysis_type,
    pgp_sym_decrypt(
        a.summary_encrypted,
        current_setting('app.encryption_key')
    )::text AS summary,
    a.recommendations,
    a.risk_level,
    a.confidence_score,
    a.status,
    a.created_at
FROM ai_medical_analysis a
JOIN users u ON u.id = a.patient_id
WHERE
    a.is_deleted = FALSE
    AND a.status IN ('pending', 'completed')
    AND a.doctor_id = NULLIF(
        current_setting('app.current_user_id', true), ''
    )::uuid
ORDER BY
    CASE a.risk_level
        WHEN 'critical' THEN 1
        WHEN 'high' THEN 2
        WHEN 'medium' THEN 3
        WHEN 'low' THEN 4
    END,
    a.created_at DESC;

-- ✅ NEW: Materialized view for doctor statistics
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_doctor_statistics AS
SELECT
    dp.doctor_id,
    dp.average_rating,
    dp.total_reviews,
    dp.total_appointments,
    COUNT(DISTINCT a.patient_id) AS unique_patients,
    AVG(EXTRACT(EPOCH FROM (a.updated_at - a.created_at))) AS avg_response_time_seconds
FROM doctor_profiles dp
LEFT JOIN appointments a 
    ON a.doctor_id = dp.doctor_id AND a.status = 'completed'
GROUP BY dp.doctor_id, dp.average_rating, dp.total_reviews, dp.total_appointments;

CREATE UNIQUE INDEX ON mv_doctor_statistics(doctor_id);

-- View: بيانات المريض مفككة التشفير
CREATE OR REPLACE VIEW v_patient_full_profile AS
SELECT
    u.id                AS patient_id,
    u.full_name,
    u.email,
    u.phone,
    u.date_of_birth,

    -- بيانات جسدية
    pp.height_cm,
    pp.weight_kg,
    pp.blood_type,
    pp.gender,

    -- BMI محسوب تلقائياً
    CASE
        WHEN pp.height_cm > 0 AND pp.weight_kg > 0 THEN
            ROUND(
                (pp.weight_kg / ((pp.height_cm / 100.0) ^ 2))::NUMERIC,
                1
            )
        ELSE NULL
    END AS bmi,

    -- معلومات شخصية
    pp.occupation,
    pp.marital_status,

    -- بيانات حساسة مفككة
    CASE
        WHEN pp.chronic_diseases_encrypted IS NOT NULL THEN
            string_to_array(
                pgp_sym_decrypt(
                    pp.chronic_diseases_encrypted,
                    current_setting('app.encryption_key')
                )::TEXT, ','
            )
        ELSE pp.chronic_diseases
    END AS chronic_diseases,

    CASE
        WHEN pp.allergies_encrypted IS NOT NULL THEN
            string_to_array(
                pgp_sym_decrypt(
                    pp.allergies_encrypted,
                    current_setting('app.encryption_key')
                )::TEXT, ','
            )
        ELSE pp.allergies
    END AS allergies,

    pp.current_medications,

    -- طوارئ
    pp.emergency_contact_name,
    pp.emergency_contact_phone,
    pp.emergency_contact_relation,

    -- تأمين
    pp.insurance_provider,
    pp.insurance_number,

    pp.created_at,
    pp.updated_at

FROM users u
LEFT JOIN patient_profiles pp ON pp.patient_id = u.id
WHERE
    u.id         = NULLIF(
        current_setting('app.current_user_id', true), ''
    )::UUID
    AND u.is_deleted = FALSE;

-- Grant
GRANT SELECT ON v_patient_full_profile TO authenticated;
-- الدكتور يشوف البيانات الطبية بس
CREATE OR REPLACE VIEW v_doctor_patient_medical_info AS
SELECT
    u.id            AS patient_id,
    u.full_name,
    u.date_of_birth,

    -- بيانات طبية مهمة للدكتور
    pp.height_cm,
    pp.weight_kg,
    pp.blood_type,
    pp.gender,

    -- BMI
    CASE
        WHEN pp.height_cm > 0 AND pp.weight_kg > 0 THEN
            ROUND(
                (pp.weight_kg / ((pp.height_cm / 100.0) ^ 2))::NUMERIC,
                1
            )
        ELSE NULL
    END AS bmi,

    -- أمراض مزمنة وحساسية (مهمة للدكتور جداً)
    CASE
        WHEN pp.chronic_diseases_encrypted IS NOT NULL THEN
            string_to_array(
                pgp_sym_decrypt(
                    pp.chronic_diseases_encrypted,
                    current_setting('app.encryption_key')
                )::TEXT, ','
            )
        ELSE pp.chronic_diseases
    END AS chronic_diseases,

    CASE
        WHEN pp.allergies_encrypted IS NOT NULL THEN
            string_to_array(
                pgp_sym_decrypt(
                    pp.allergies_encrypted,
                    current_setting('app.encryption_key')
                )::TEXT, ','
            )
        ELSE pp.allergies
    END AS allergies,

    pp.current_medications,

    -- طوارئ (مهم للدكتور)
    pp.emergency_contact_name,
    pp.emergency_contact_phone

FROM users u
LEFT JOIN patient_profiles pp ON pp.patient_id = u.id
WHERE
    u.role       = 'patient'
    AND u.is_deleted = FALSE
    AND EXISTS (
        -- الدكتور يشوف بس مرضاه اللي عنده appointments
        SELECT 1 FROM appointments a
        WHERE a.patient_id = u.id
          AND a.doctor_id  = NULLIF(
              current_setting('app.current_user_id', true), ''
          )::UUID
    );

-- Grant
GRANT SELECT ON v_doctor_patient_medical_info TO authenticated;

-- =======================================
-- ADD LIVE CLINIC COLUMNS
-- =======================================

ALTER TABLE doctor_profiles 
ADD COLUMN IF NOT EXISTS live_status VARCHAR(50) DEFAULT 'offline' 
CHECK (live_status IN ('offline', 'online', 'busy'));

ALTER TABLE doctor_profiles 
ADD COLUMN IF NOT EXISTS live_queue UUID[] DEFAULT '{}';

-- Add comment for documentation
COMMENT ON COLUMN doctor_profiles.live_status IS 'Doctor live clinic status: offline, online, busy';
COMMENT ON COLUMN doctor_profiles.live_queue IS 'Array of patient UUIDs waiting in queue';

-- =======================================
-- CREATE INDEX FOR LIVE STATUS
-- =======================================

CREATE INDEX IF NOT EXISTS idx_doctor_profiles_live_status 
ON doctor_profiles(live_status) 
WHERE live_status != 'offline';

-- =======================================
-- CREATE VIEW FOR ONLINE DOCTORS
-- =======================================

CREATE OR REPLACE VIEW v_online_doctors AS
SELECT
    dp.doctor_id,
    u.full_name AS doctor_name,
    s.name AS specialization,
    dp.live_status,
    array_length(dp.live_queue, 1) AS queue_length,
    dp.consultation_fee,
    dp.average_rating,
    dp.profile_image_url
FROM doctor_profiles dp
JOIN users u ON u.id = dp.doctor_id
LEFT JOIN specializations s ON s.id = u.specialization_id
WHERE 
    dp.live_status IN ('online', 'busy')
    AND u.is_active = TRUE
    AND u.is_deleted = FALSE
    AND dp.is_verified = TRUE
ORDER BY 
    CASE dp.live_status 
        WHEN 'online' THEN 1 
        WHEN 'busy' THEN 2 
    END,
    array_length(dp.live_queue, 1) ASC NULLS FIRST;

-- Grant access to backend user
GRANT SELECT ON v_online_doctors TO backend_user;

-- =======================================
-- HELPER FUNCTIONS
-- =======================================

-- Add patient to queue
CREATE OR REPLACE FUNCTION add_to_live_queue(
    p_doctor_id UUID,
    p_patient_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    -- Check if patient already in queue
    IF EXISTS (
        SELECT 1 FROM doctor_profiles
        WHERE doctor_id = p_doctor_id
          AND p_patient_id = ANY(live_queue)
    ) THEN
        RAISE EXCEPTION 'Patient already in queue';
    END IF;

    -- Add to queue
    UPDATE doctor_profiles
    SET 
        live_queue = array_append(live_queue, p_patient_id),
        live_status = CASE 
            WHEN live_status = 'offline' THEN 'online'
            ELSE live_status
        END,
        updated_at = NOW()
    WHERE doctor_id = p_doctor_id;

    RETURN TRUE;
END;
$$;

-- Remove patient from queue
CREATE OR REPLACE FUNCTION remove_from_live_queue(
    p_doctor_id UUID,
    p_patient_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    UPDATE doctor_profiles
    SET 
        live_queue = array_remove(live_queue, p_patient_id),
        live_status = CASE 
            WHEN array_length(array_remove(live_queue, p_patient_id), 1) IS NULL 
            THEN 'online'
            ELSE live_status
        END,
        updated_at = NOW()
    WHERE doctor_id = p_doctor_id;

    RETURN TRUE;
END;
$$;

-- Get next patient in queue
CREATE OR REPLACE FUNCTION get_next_patient(
    p_doctor_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_patient_id UUID;
BEGIN
    SELECT live_queue[1] INTO v_patient_id
    FROM doctor_profiles
    WHERE doctor_id = p_doctor_id;

    RETURN v_patient_id;
END;
$$;

-- Set doctor live status
CREATE OR REPLACE FUNCTION set_live_status(
    p_doctor_id UUID,
    p_status VARCHAR
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    IF p_status NOT IN ('offline', 'online', 'busy') THEN
        RAISE EXCEPTION 'Invalid status. Must be: offline, online, or busy';
    END IF;

    UPDATE doctor_profiles
    SET 
        live_status = p_status,
        live_queue = CASE 
            WHEN p_status = 'offline' THEN '{}'::UUID[]
            ELSE live_queue
        END,
        updated_at = NOW()
    WHERE doctor_id = p_doctor_id;

    RETURN TRUE;
END;
$$;

-- Grant execute to backend user
GRANT EXECUTE ON FUNCTION add_to_live_queue(UUID, UUID) TO backend_user;
GRANT EXECUTE ON FUNCTION remove_from_live_queue(UUID, UUID) TO backend_user;
GRANT EXECUTE ON FUNCTION get_next_patient(UUID) TO backend_user;
GRANT EXECUTE ON FUNCTION set_live_status(UUID, VARCHAR) TO backend_user;

-- =======================================
-- 🔒 7. ROW LEVEL SECURITY (RLS)
-- =======================================

-- Enable RLS on all tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE users FORCE ROW LEVEL SECURITY;

ALTER TABLE medical_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE medical_records FORCE ROW LEVEL SECURITY;

ALTER TABLE appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE appointments FORCE ROW LEVEL SECURITY;

ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications FORCE ROW LEVEL SECURITY;

ALTER TABLE files ENABLE ROW LEVEL SECURITY;
ALTER TABLE files FORCE ROW LEVEL SECURITY;

ALTER TABLE doctor_availability ENABLE ROW LEVEL SECURITY;
ALTER TABLE doctor_availability FORCE ROW LEVEL SECURITY;

ALTER TABLE vital_readings ENABLE ROW LEVEL SECURITY;
ALTER TABLE vital_readings FORCE ROW LEVEL SECURITY;

ALTER TABLE ai_predictions ENABLE ROW LEVEL SECURITY;
ALTER TABLE ai_predictions FORCE ROW LEVEL SECURITY;

ALTER TABLE device_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_tokens FORCE ROW LEVEL SECURITY;

ALTER TABLE emergency_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE emergency_events FORCE ROW LEVEL SECURITY;

ALTER TABLE api_rate_limits ENABLE ROW LEVEL SECURITY;
ALTER TABLE api_rate_limits FORCE ROW LEVEL SECURITY;

ALTER TABLE wearable_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE wearable_devices FORCE ROW LEVEL SECURITY;

ALTER TABLE device_sync_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_sync_logs FORCE ROW LEVEL SECURITY;

ALTER TABLE doctor_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE doctor_profiles FORCE ROW LEVEL SECURITY;

ALTER TABLE doctor_certificates ENABLE ROW LEVEL SECURITY;
ALTER TABLE doctor_certificates FORCE ROW LEVEL SECURITY;

ALTER TABLE doctor_reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE doctor_reviews FORCE ROW LEVEL SECURITY;

ALTER TABLE chat_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_sessions FORCE ROW LEVEL SECURITY;

ALTER TABLE chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_messages FORCE ROW LEVEL SECURITY;

ALTER TABLE ai_medical_analysis ENABLE ROW LEVEL SECURITY;
ALTER TABLE ai_medical_analysis FORCE ROW LEVEL SECURITY;

ALTER TABLE ai_analysis_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE ai_analysis_history FORCE ROW LEVEL SECURITY;

ALTER TABLE record_medications ENABLE ROW LEVEL SECURITY;
ALTER TABLE record_medications FORCE ROW LEVEL SECURITY;

-- =======================================
-- USERS POLICIES
-- =======================================

-- User can view self
CREATE POLICY user_view_self ON users
FOR SELECT
USING (
    id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- User can view doctors
CREATE POLICY user_view_doctors ON users
FOR SELECT
USING (
    role = 'doctor'
    AND is_active = TRUE
    AND is_deleted = FALSE
);

-- Doctor can view own patients
CREATE POLICY doctor_view_own_patients ON users
FOR SELECT
USING (
    role = 'patient'
    AND is_deleted = FALSE
    AND EXISTS (
        SELECT 1 FROM appointments a
        WHERE
            a.patient_id = users.id
            AND a.doctor_id = NULLIF(
                current_setting('app.current_user_id', true), ''
            )::uuid
    )
);

-- User can update self
CREATE POLICY user_update_self ON users
FOR UPDATE
USING (
    id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Admin full access
CREATE POLICY admin_full_access ON users
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- MEDICAL RECORDS POLICIES
-- =======================================

-- Patient can select own records
CREATE POLICY patient_select_records ON medical_records
FOR SELECT
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Doctor can select
CREATE POLICY doctor_select_records ON medical_records
FOR SELECT
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Doctor can insert
CREATE POLICY doctor_insert_records ON medical_records
FOR INSERT
WITH CHECK (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Doctor can update
CREATE POLICY doctor_update_records ON medical_records
FOR UPDATE
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Doctor can delete
CREATE POLICY doctor_delete_records ON medical_records
FOR DELETE
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Chatbot can select
CREATE POLICY chatbot_select_records ON medical_records
FOR SELECT
USING (
    current_setting('app.current_user_role', true) = 'chatbot'
);

-- Admin full access
CREATE POLICY admin_full_records ON medical_records
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- APPOINTMENTS POLICIES
-- =======================================

-- Patient can select
CREATE POLICY patient_select_appointments ON appointments
FOR SELECT
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Patient can insert
CREATE POLICY patient_insert_appointments ON appointments
FOR INSERT
WITH CHECK (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Patient can update
CREATE POLICY patient_update_appointments ON appointments
FOR UPDATE
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Patient can delete
CREATE POLICY patient_delete_appointments ON appointments
FOR DELETE
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Doctor can select
CREATE POLICY doctor_select_appointments ON appointments
FOR SELECT
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- Admin full access
CREATE POLICY admin_full_appointments ON appointments
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- NOTIFICATIONS POLICIES
-- =======================================

CREATE POLICY user_can_manage_own_notifications ON notifications
FOR ALL
USING (
    user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY admin_full_access_notifications ON notifications
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- DOCTOR AVAILABILITY POLICIES
-- =======================================

CREATE POLICY user_can_view_doctor_availability ON doctor_availability
FOR SELECT
USING (true);

CREATE POLICY doctor_can_manage_availability ON doctor_availability
FOR ALL
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY admin_full_access_availability ON doctor_availability
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- FILES POLICIES
-- =======================================

CREATE POLICY user_can_access_files_via_records ON files
FOR SELECT
USING (
    EXISTS (
        SELECT 1
        FROM medical_records mr
        WHERE mr.id = files.record_id
          AND (
            mr.patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
            OR mr.doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
            OR current_setting('app.current_user_role', true) = 'admin'
          )
    )
);

CREATE POLICY admin_full_access_files ON files
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- VITAL READINGS POLICIES
-- =======================================

CREATE POLICY patient_select_vitals ON vital_readings
FOR SELECT
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_select_vitals ON vital_readings
FOR SELECT
USING (
    EXISTS (
        SELECT 1 FROM appointments a
        WHERE
            a.patient_id = vital_readings.patient_id
            AND a.doctor_id = NULLIF(
                current_setting('app.current_user_id', true), ''
            )::uuid
            AND a.status = 'completed'
    )
);

CREATE POLICY admin_full_vitals ON vital_readings
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- AI PREDICTIONS POLICIES
-- =======================================

CREATE POLICY patient_select_predictions ON ai_predictions
FOR SELECT
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_select_predictions ON ai_predictions
FOR SELECT
USING (
    EXISTS (
        SELECT 1 FROM appointments a
        WHERE
            a.patient_id = ai_predictions.patient_id
            AND a.doctor_id = NULLIF(
                current_setting('app.current_user_id', true), ''
            )::uuid
    )
);

CREATE POLICY chatbot_full_predictions ON ai_predictions
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'chatbot'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'chatbot'
);

CREATE POLICY admin_full_predictions ON ai_predictions
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- DEVICE TOKENS POLICIES
-- =======================================

CREATE POLICY user_own_device_tokens ON device_tokens
FOR ALL
USING (
    user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY admin_full_device_tokens ON device_tokens
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- EMERGENCY EVENTS POLICIES
-- =======================================

CREATE POLICY patient_view_own_emergencies ON emergency_events
FOR SELECT
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_view_emergencies ON emergency_events
FOR SELECT
USING (
    current_setting('app.current_user_role', true) = 'doctor'
    AND EXISTS (
        SELECT 1 FROM appointments a
        WHERE a.patient_id = emergency_events.patient_id
          AND a.doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
    )
);

CREATE POLICY patient_insert_emergency ON emergency_events
FOR INSERT
WITH CHECK (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY admin_full_emergencies ON emergency_events
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- API RATE LIMITS POLICIES
-- =======================================

CREATE POLICY user_own_rate_limit ON api_rate_limits
FOR ALL
USING (
    user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
    OR current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

-- =======================================
-- WEARABLE DEVICES POLICIES
-- =======================================

CREATE POLICY patient_own_devices ON wearable_devices
FOR ALL
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY admin_full_devices ON wearable_devices
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- DEVICE SYNC LOGS POLICIES
-- =======================================

CREATE POLICY owner_view_sync_logs ON device_sync_logs
FOR SELECT
USING (
    EXISTS (
        SELECT 1 FROM wearable_devices wd
        WHERE wd.id = device_sync_logs.device_id
          AND wd.patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
    )
    OR current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- DOCTOR PROFILES POLICIES
-- =======================================

CREATE POLICY public_select_doctor_profiles ON doctor_profiles
FOR SELECT
USING (true);

CREATE POLICY admin_full_doctor_profiles ON doctor_profiles
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- DOCTOR CERTIFICATES POLICIES
-- =======================================

CREATE POLICY public_select_certificates ON doctor_certificates
FOR SELECT
USING (is_verified = TRUE);

CREATE POLICY admin_full_certificates ON doctor_certificates
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- DOCTOR REVIEWS POLICIES
-- =======================================

CREATE POLICY public_select_reviews ON doctor_reviews
FOR SELECT
USING (is_visible = TRUE);

CREATE POLICY patient_insert_review ON doctor_reviews
FOR INSERT
WITH CHECK (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY admin_full_reviews ON doctor_reviews
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- CHAT SESSIONS POLICIES
-- =======================================

CREATE POLICY user_own_sessions ON chat_sessions
FOR ALL
USING (
    user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY admin_full_sessions ON chat_sessions
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- CHAT MESSAGES POLICIES
-- =======================================

CREATE POLICY user_select_messages ON chat_messages
FOR SELECT
USING (
    EXISTS (
        SELECT 1 FROM chat_sessions cs
        WHERE cs.id = chat_messages.session_id
          AND cs.user_id = NULLIF(
                current_setting('app.current_user_id', true), ''
          )::uuid
    )
);

CREATE POLICY user_insert_messages ON chat_messages
FOR INSERT
WITH CHECK (
    role = 'user'
    AND user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY chatbot_select_messages ON chat_messages
FOR SELECT
USING (
    current_setting('app.current_user_role', true) = 'chatbot'
);

CREATE POLICY chatbot_insert_messages ON chat_messages
FOR INSERT
WITH CHECK (
    role = 'assistant'
    AND current_setting('app.current_user_role', true) = 'chatbot'
);

CREATE POLICY admin_full_messages ON chat_messages
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- AI MEDICAL ANALYSIS POLICIES
-- =======================================

CREATE POLICY patient_select_analysis ON ai_medical_analysis
FOR SELECT
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_select_analysis ON ai_medical_analysis
FOR SELECT
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_update_analysis ON ai_medical_analysis
FOR UPDATE
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY chatbot_insert_analysis ON ai_medical_analysis
FOR INSERT
WITH CHECK (
    current_setting('app.current_user_role', true) = 'chatbot'
);

CREATE POLICY chatbot_update_analysis ON ai_medical_analysis
FOR UPDATE
USING (
    current_setting('app.current_user_role', true) = 'chatbot'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'chatbot'
);

CREATE POLICY admin_full_analysis ON ai_medical_analysis
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- =======================================
-- AI ANALYSIS HISTORY POLICIES
-- =======================================

CREATE POLICY patient_select_history ON ai_analysis_history
FOR SELECT
USING (
    EXISTS (
        SELECT 1 FROM ai_medical_analysis a
        WHERE a.id = ai_analysis_history.analysis_id
          AND a.patient_id = NULLIF(
              current_setting('app.current_user_id', true), ''
          )::uuid
    )
);

CREATE POLICY doctor_select_history ON ai_analysis_history
FOR SELECT
USING (
    EXISTS (
        SELECT 1 FROM ai_medical_analysis a
        WHERE a.id = ai_analysis_history.analysis_id
          AND a.doctor_id = NULLIF(
              current_setting('app.current_user_id', true), ''
          )::uuid
    )
);

CREATE POLICY admin_full_history ON ai_analysis_history
FOR ALL
USING (
    current_setting('app.current_user_role', true) = 'admin'
)
WITH CHECK (
    current_setting('app.current_user_role', true) = 'admin'
);

-- Prevent direct inserts (only through trigger)
CREATE POLICY no_insert_history ON ai_analysis_history
FOR INSERT
WITH CHECK (false);

-- =======================================
-- RECORD MEDICATIONS POLICIES
-- =======================================

CREATE POLICY rm_access_via_record ON record_medications
FOR ALL
USING (
    EXISTS (
        SELECT 1 FROM medical_records mr
        WHERE mr.id = record_medications.record_id
          AND (
            mr.patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
            OR mr.doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
            OR current_setting('app.current_user_role', true) = 'admin'
          )
    )
)
WITH CHECK (
    EXISTS (
        SELECT 1 FROM medical_records mr
        WHERE mr.id = record_medications.record_id
          AND (
            mr.doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
            OR current_setting('app.current_user_role', true) = 'admin'
          )
    )
);


-- =======================================
-- RLS POLICIES FOR LIVE QUEUE
-- =======================================

-- Doctor can manage their own live status
CREATE POLICY doctor_manage_live_status
ON doctor_profiles
FOR UPDATE
USING (
    doctor_id = NULLIF(
        current_setting('app.current_user_id', true), ''
    )::uuid
)
WITH CHECK (
    doctor_id = NULLIF(
        current_setting('app.current_user_id', true), ''
    )::uuid
);;

-- Logging
DO $$
BEGIN
    RAISE NOTICE '✅ Live clinic feature added successfully';
    RAISE NOTICE '🏥 New columns: live_status, live_queue';
    RAISE NOTICE '📊 New view: v_online_doctors';
    RAISE NOTICE '🔧 Helper functions: 4';
END$$;
-----------------------------------------
---------------patient_profiles----------------
----------------------------
-- Enable RLS
ALTER TABLE patient_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE patient_profiles FORCE  ROW LEVEL SECURITY;

-- المريض يشوف بياناته بس
CREATE POLICY patient_view_own_profile ON patient_profiles
    FOR SELECT
    USING (
        patient_id = NULLIF(
            current_setting('app.current_user_id', true), ''
        )::UUID
    );

-- المريض يعدل بياناته
CREATE POLICY patient_update_own_profile ON patient_profiles
    FOR UPDATE
    USING (
        patient_id = NULLIF(
            current_setting('app.current_user_id', true), ''
        )::UUID
    )
    WITH CHECK (
        patient_id = NULLIF(
            current_setting('app.current_user_id', true), ''
        )::UUID
    );

-- المريض ينشئ ملفه
CREATE POLICY patient_insert_own_profile ON patient_profiles
    FOR INSERT
    WITH CHECK (
        patient_id = NULLIF(
            current_setting('app.current_user_id', true), ''
        )::UUID
    );

-- الدكتور يشوف بيانات مرضاه بس
CREATE POLICY doctor_view_patient_profile ON patient_profiles
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM appointments a
            WHERE a.patient_id = patient_profiles.patient_id
              AND a.doctor_id  = NULLIF(
                  current_setting('app.current_user_id', true), ''
              )::UUID
        )
    );

-- Admin
CREATE POLICY admin_full_patient_profiles ON patient_profiles
    FOR ALL
    USING (
        current_setting('app.current_user_role', true) = 'admin'
    )
    WITH CHECK (
        current_setting('app.current_user_role', true) = 'admin'
    );


SELECT * FROM v_online_doctors;
-- =======================================
-- 👨‍💻 8. BACKEND USER & PERMISSIONS
-- =======================================

-- Create backend user
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'backend_user') THEN
        CREATE USER backend_user WITH PASSWORD 'CHANGE_ME_IN_PRODUCTION';
    END IF;
END$$;

-- Revoke all public access
REVOKE ALL ON DATABASE myhealth_db FROM PUBLIC;
GRANT ALL ON DATABASE myhealth_db TO postgres;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;

-- Grant minimal access
GRANT CONNECT ON DATABASE myhealth_db TO backend_user;
GRANT USAGE ON SCHEMA public TO backend_user;

-- Table grants (read-only lookups)
GRANT SELECT ON specializations TO backend_user;
GRANT SELECT ON medications TO backend_user;
GRANT SELECT ON hospitals TO backend_user;

-- Core operational tables
GRANT SELECT, INSERT, UPDATE ON users TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON appointments TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON medical_records TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON record_medications TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON notifications TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON files TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON doctor_availability TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON vital_readings TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON ai_predictions TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON emergency_events TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON wearable_devices TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON device_sync_logs TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON device_tokens TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON api_rate_limits TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON chat_sessions TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON chat_messages TO backend_user;
GRANT SELECT, INSERT, UPDATE ON ai_medical_analysis TO backend_user;
GRANT SELECT ON ai_analysis_history TO backend_user;

-- Doctor profiles (Admin controls)
GRANT SELECT ON doctor_profiles TO backend_user;
GRANT SELECT ON doctor_certificates TO backend_user;
GRANT SELECT, INSERT ON doctor_reviews TO backend_user;

-- Audit logs (read-only)
GRANT SELECT ON audit_logs_all TO backend_user;

-- System settings (read-only)
GRANT SELECT ON system_settings TO backend_user;

-- Sequences
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO backend_user;

-- Views
GRANT SELECT ON v_user_profile TO backend_user;
GRANT UPDATE ON v_user_profile TO backend_user;
GRANT SELECT ON v_doctors_public TO backend_user;
GRANT SELECT ON v_doctor_patients TO backend_user;
GRANT SELECT ON v_patient_profile TO backend_user;
GRANT SELECT ON v_medical_records_decrypted TO backend_user;
GRANT SELECT ON v_doctor_booking_profile TO backend_user;
GRANT SELECT ON v_doctor_available_slots TO backend_user;
GRANT SELECT ON v_doctor_booked_times TO backend_user;
GRANT SELECT ON v_user_chat_sessions TO backend_user;
GRANT SELECT ON v_chat_messages_decrypted TO backend_user;
GRANT SELECT ON v_patient_ai_analysis TO backend_user;
GRANT SELECT ON v_doctor_pending_analysis TO backend_user;
GRANT SELECT ON mv_doctor_statistics TO backend_user;

-- =======================================
-- 9. ADMIN FUNCTIONS (SECURITY DEFINER)
-- =======================================

-- Admin users function
CREATE OR REPLACE FUNCTION get_all_users_admin()
RETURNS SETOF v_admin_users
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF current_setting('app.current_user_role', true) != 'admin' THEN
        RAISE EXCEPTION 'Access denied: admin only';
    END IF;

    RETURN QUERY SELECT * FROM v_admin_users;
END;
$$;

GRANT EXECUTE ON FUNCTION get_all_users_admin() TO backend_user;

-- Admin doctor management function
CREATE OR REPLACE FUNCTION get_admin_doctor_management()
RETURNS SETOF v_admin_doctor_management
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF current_setting('app.current_user_role', true) != 'admin' THEN
        RAISE EXCEPTION 'Access denied: admin only';
    END IF;

    RETURN QUERY SELECT * FROM v_admin_doctor_management;
END;
$$;

GRANT EXECUTE ON FUNCTION get_admin_doctor_management() TO backend_user;

-- Cleanup functions
GRANT EXECUTE ON FUNCTION cleanup_deleted_records(INT) TO backend_user;
GRANT EXECUTE ON FUNCTION cleanup_old_audit_partitions(INT) TO backend_user;

-- =======================================
-- 🎯 10. FINAL CONFIGURATION
-- =======================================

-- Set PostgreSQL parameters for security
ALTER DATABASE myhealth_db SET statement_timeout = '30s';
ALTER DATABASE myhealth_db SET idle_in_transaction_session_timeout = '60s';
ALTER DATABASE myhealth_db SET log_statement = 'mod';
ALTER DATABASE myhealth_db SET log_min_duration_statement = 1000;

-- =======================================
-- ✅ SCHEMA VALIDATION
-- =======================================

DO $$
BEGIN
    RAISE NOTICE '✅ MyHealthDB v1.3 schema created successfully!';
    RAISE NOTICE '📊 Tables: %', (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE');
    RAISE NOTICE '📋 Views: %', (SELECT COUNT(*) FROM information_schema.views WHERE table_schema = 'public');
    RAISE NOTICE '⚡ Indexes: %', (SELECT COUNT(*) FROM pg_indexes WHERE schemaname = 'public');
    RAISE NOTICE '🔐 RLS Policies: %', (SELECT COUNT(*) FROM pg_policies);
    RAISE NOTICE '🔧 Functions: %', (SELECT COUNT(*) FROM pg_proc WHERE pronamespace = 'public'::regnamespace);
END$$;

