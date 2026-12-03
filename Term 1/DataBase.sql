/*
 * =========================================================
 * 🚀 MyHealthDB v1.2 - Final Production Schema (CLEANED)
 * =========================================================
*/

-- Step 1:   enable UUID support
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

-- =======================================
-- 🧱 1. TABLES (الجداول الأساسية)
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
    email TEXT UNIQUE NOT NULL,
    phone TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    role TEXT CHECK (role IN ('patient', 'doctor', 'admin')) NOT NULL,
    specialization_id INT REFERENCES specializations(id),
    date_of_birth DATE,
    is_active BOOLEAN DEFAULT TRUE,
    is_deleted BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

------ ✅ Mail and phone encryption (optional columns)
ALTER TABLE users ADD COLUMN IF NOT EXISTS email_encrypted BYTEA;
ALTER TABLE users ADD COLUMN IF NOT EXISTS phone_encrypted BYTEA;

-- TABLE: appointments
CREATE TABLE IF NOT EXISTS appointments (
    id SERIAL PRIMARY KEY,
    patient_id UUID REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID REFERENCES users(id),
    appointment_time TIMESTAMP NOT NULL,
    duration_minutes INT DEFAULT 30,
    status TEXT DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'completed', 'cancelled')),
    notes TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    CONSTRAINT chk_appointment_time CHECK (appointment_time >= NOW())
);

-- TABLE: medical_records
CREATE TABLE IF NOT EXISTS medical_records (
    id SERIAL PRIMARY KEY,
    patient_id UUID REFERENCES users(id) ON DELETE CASCADE,
    doctor_id UUID REFERENCES users(id),
    record_type TEXT CHECK (record_type IN ('diagnosis', 'prescription', 'test')),
    diagnosis TEXT, 
    notes TEXT,     
    is_deleted BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    diagnosis_encrypted BYTEA,
    notes_encrypted BYTEA
);

-- TABLE: medications
CREATE TABLE IF NOT EXISTS medications (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT,
    dosage TEXT,
    side_effects TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

-- TABLE: record_medications (many-to-many)
CREATE TABLE IF NOT EXISTS record_medications (
    record_id INT REFERENCES medical_records(id) ON DELETE CASCADE,
    medication_id INT REFERENCES medications(id) ON DELETE CASCADE,
    dosage TEXT,
    duration_days INT,
    PRIMARY KEY (record_id, medication_id)
);

-- TABLE: notifications
CREATE TABLE IF NOT EXISTS notifications (
    id SERIAL PRIMARY KEY,
    user_id UUID REFERENCES users(id),
    message TEXT NOT NULL,
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW()
);

-- TABLE: files (For S3/Firebase Storage URLs)
CREATE TABLE IF NOT EXISTS files (
    id SERIAL PRIMARY KEY,
    record_id INT REFERENCES medical_records(id) ON DELETE CASCADE,
    file_url TEXT NOT NULL,
    file_type TEXT CHECK (file_type IN ('PDF', 'JPG', 'PNG', 'DICOM')),
    uploaded_at TIMESTAMP DEFAULT NOW()
);

-- TABLE: doctor_availability (New Feature)
CREATE TABLE IF NOT EXISTS doctor_availability (
    id SERIAL PRIMARY KEY,
    doctor_id UUID REFERENCES users(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    created_at TIMESTAMP DEFAULT NOW(),
    CONSTRAINT unique_doctor_day UNIQUE (doctor_id, day_of_week)
);

-- =======================================
-- 📱 2. APP CONTROL (Configuration Check)
-- =======================================

-- 1. Create the table (if it doesn't exist)
CREATE TABLE IF NOT EXISTS system_settings (
    key TEXT PRIMARY KEY,
    value TEXT,
    updated_at TIMESTAMP DEFAULT NOW()
);

-- 2. Insert or Update the data 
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
    ('session_timeout_minutes', '60')
ON CONFLICT (key) DO UPDATE
SET 
    value = EXCLUDED.value, 
    updated_at = NOW();

-- =======================================
-- 🕵️ 3. AUDITING (Professional Audit System)
-- =======================================

-- 1. Create the primary partitioned table (empty)
CREATE TABLE audit_logs_all (
    id BIGSERIAL NOT NULL,
    table_name TEXT NOT NULL,
    operation TEXT NOT NULL,
    changed_by UUID,
    changed_at TIMESTAMP NOT NULL DEFAULT now(),
    row_data JSONB
) PARTITION BY RANGE (changed_at);

-- 2. Add the composite primary key (includes the partition column)
ALTER TABLE audit_logs_all ADD PRIMARY KEY (id, changed_at);

-- 3. (THE FIX) إنشاء قسم الشهر الحالي يدوياً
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

-- 4. Add function to automatically create partitions (for future months)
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

    EXECUTE format('
        CREATE TABLE IF NOT EXISTS %I PARTITION OF audit_logs_all
        FOR VALUES FROM (%L) TO (%L);
    ', partition_name, start_date, end_date);

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 5. Bind the function to the trigger
CREATE TRIGGER trg_create_audit_all_partition
BEFORE INSERT ON audit_logs_all
FOR EACH ROW
EXECUTE FUNCTION create_monthly_audit_all_partition();

-- 6. The "Safe" Audit Function (Handles NULL User ID)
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

-- 7. Attach audit triggers to sensitive tables
CREATE TRIGGER trg_audit_users_full
AFTER INSERT OR UPDATE OR DELETE ON users
FOR EACH ROW EXECUTE FUNCTION full_audit();

CREATE TRIGGER trg_audit_records_full
AFTER INSERT OR UPDATE OR DELETE ON medical_records
FOR EACH ROW EXECUTE FUNCTION full_audit();

CREATE TRIGGER trg_audit_system_settings_full
AFTER INSERT OR UPDATE OR DELETE ON system_settings
FOR EACH ROW EXECUTE FUNCTION full_audit();


-- =======================================
-- 🧰 4. TRIGGERS (Automation Functions)
-- =======================================

-- 4.1. AUTO UPDATE "updated_at" FIELD
CREATE OR REPLACE FUNCTION update_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_users
BEFORE UPDATE ON users
FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_update_records
BEFORE UPDATE ON medical_records
FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

-- 4.2. AUTO ENCRYPTION FOR MEDICAL DATA
CREATE OR REPLACE FUNCTION encrypt_medical_data()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.diagnosis IS NOT NULL THEN
        NEW.diagnosis_encrypted := pgp_sym_encrypt(NEW.diagnosis, current_setting('app.encryption_key'));
        NEW.diagnosis := NULL;
    END IF;

    IF NEW.notes IS NOT NULL THEN
        NEW.notes_encrypted := pgp_sym_encrypt(NEW.notes, current_setting('app.encryption_key'));
        NEW.notes := NULL;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_encrypt_medical_data
BEFORE INSERT OR UPDATE ON medical_records
FOR EACH ROW
EXECUTE FUNCTION encrypt_medical_data();

-- 4.3. AUTO ENCRYPTION FOR USER PASSWORD
CREATE OR REPLACE FUNCTION encrypt_password()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' OR (TG_OP = 'UPDATE' AND NEW.password_hash IS DISTINCT FROM OLD.password_hash) THEN
        NEW.password_hash := crypt(NEW.password_hash, gen_salt('bf'));
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_encrypt_password
BEFORE INSERT OR UPDATE ON users
FOR EACH ROW
EXECUTE FUNCTION encrypt_password();

-- =======================================
-- ⚡ 5. PERFORMANCE (Indexes)
-- =======================================
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);
CREATE INDEX IF NOT EXISTS idx_users_phone ON users(phone);
CREATE INDEX IF NOT EXISTS idx_records_patient_id ON medical_records(patient_id);
CREATE INDEX IF NOT EXISTS idx_records_doctor_id ON medical_records(doctor_id);
CREATE INDEX IF NOT EXISTS idx_appointments_doctor_id ON appointments(doctor_id);
CREATE INDEX IF NOT EXISTS idx_appointments_patient_id ON appointments(patient_id);
CREATE INDEX IF NOT EXISTS idx_medical_records_record_type ON medical_records(record_type);
CREATE INDEX IF NOT EXISTS idx_appointments_status_time ON appointments(status, appointment_time);
CREATE INDEX IF NOT EXISTS idx_audit_logs_table ON audit_logs_all(table_name);

-- =======================================
-- 🔒 6. SECURITY (RLS - Row Level Security)
-- =======================================

-- --- Activate RLS on base tables ---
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


-- --- User table policies (users) ---
CREATE POLICY user_can_manage_own_data ON users
FOR ALL
USING (id = current_setting('app.current_user_id', true)::uuid);

-- --- Medical Records Table Policies (medical_records) ---
CREATE POLICY patient_can_view_own_records ON medical_records
FOR SELECT
USING (patient_id = current_setting('app.current_user_id', true)::uuid);

CREATE POLICY doctor_can_manage_patient_records ON medical_records
FOR ALL
USING (doctor_id = current_setting('app.current_user_id', true)::uuid);

-- --- Appointments Table Policies ---
CREATE POLICY patient_can_manage_appointments ON appointments
FOR ALL
USING (patient_id = current_setting('app.current_user_id', true)::uuid);

CREATE POLICY doctor_can_manage_appointments ON appointments
FOR ALL
USING (doctor_id = current_setting('app.current_user_id', true)::uuid);

-- --- Other Tables (Simple RLS) ---
CREATE POLICY user_can_manage_own_notifications ON notifications
FOR ALL
USING (user_id = current_setting('app.current_user_id', true)::uuid);

CREATE POLICY user_can_view_doctor_availability ON doctor_availability
FOR SELECT
USING (true); 

CREATE POLICY doctor_can_manage_availability ON doctor_availability
FOR ALL
USING (doctor_id = current_setting('app.current_user_id', true)::uuid);

-- (RLS for 'files' is handled by its link to 'medical_records')
CREATE POLICY user_can_access_files_via_records ON files
FOR SELECT
USING (
    EXISTS (
        SELECT 1 FROM medical_records mr
        WHERE mr.id = files.record_id
    )
);

-- --- Admin Policy (Applies to all tables) ---
CREATE POLICY admin_bypass_rls_users ON users
FOR ALL
USING (current_setting('app.current_user_role', true) = 'admin');

CREATE POLICY admin_bypass_rls_records ON medical_records
FOR ALL
USING (current_setting('app.current_user_role', true) = 'admin');

CREATE POLICY admin_bypass_rls_appointments ON appointments
FOR ALL
USING (current_setting('app.current_user_role', true) = 'admin');

CREATE POLICY admin_bypass_rls_notifications ON notifications
FOR ALL
USING (current_setting('app.current_user_role', true) = 'admin');

CREATE POLICY admin_bypass_rls_files ON files
FOR ALL
USING (current_setting('app.current_user_role', true) = 'admin');

CREATE POLICY admin_bypass_rls_availability ON doctor_availability
FOR ALL
USING (current_setting('app.current_user_role', true) = 'admin');


-- =======================================
-- 👨‍💻 7. SECURITY (Backend User & Privileges)
-- =======================================

-- 1. Create the user (if it doesn't exist)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'backend_user') THEN
        CREATE USER backend_user WITH PASSWORD 'StrongPassword123@a87w#V!';
    END IF;
END$$;

-- 2. Revoke all public access
REVOKE ALL ON DATABASE myhealth_db FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;

-- 3. Grant specific privileges to the backend_user
GRANT CONNECT ON DATABASE myhealth_db TO backend_user;
GRANT USAGE ON SCHEMA public TO backend_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO backend_user;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO backend_user;

-- 4. Set special (secure) privileges for the settings table
GRANT SELECT ON system_settings TO backend_user;
REVOKE INSERT, UPDATE, DELETE ON system_settings FROM backend_user;

-- 5. Give privileges for the new tables
GRANT SELECT, INSERT, UPDATE, DELETE ON doctor_availability TO backend_user;


-- =======================================
-- ⚙️ 8. FINAL CONFIGURATION
-- =======================================

-- Set default values for custom settings
ALTER DATABASE myhealth_db SET app.current_user_id = '';
ALTER DATABASE myhealth_db SET app.current_user_role = '';
SET app.encryption_key = 'SuperSecretKeyFromEnv'; 

-- Create the decrypted view
CREATE OR REPLACE VIEW v_medical_records_decrypted AS
SELECT
    id,
    patient_id,
    doctor_id,
    pgp_sym_decrypt(diagnosis_encrypted, current_setting('app.encryption_key'))::text AS diagnosis,
    pgp_sym_decrypt(notes_encrypted, current_setting('app.encryption_key'))::text AS notes,
    created_at,
    updated_at
FROM medical_records;

-- Grant SELECT on the view to the backend user
GRANT SELECT ON v_medical_records_decrypted TO backend_user;