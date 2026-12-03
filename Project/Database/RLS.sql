/*
 * =========================================================
 * 🔒 MyHealthDB v1.3 - Row Level Security (RLS)
 * =========================================================
 * Description: All RLS policies
 * Dependencies: 02_tables.sql
 * Run Order: 7
 * =========================================================
*/

-- =======================================
-- ENABLE RLS ON ALL TABLES
-- =======================================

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

CREATE POLICY patient_select_records ON medical_records
FOR SELECT
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_select_records ON medical_records
FOR SELECT
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_insert_records ON medical_records
FOR INSERT
WITH CHECK (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_update_records ON medical_records
FOR UPDATE
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_delete_records ON medical_records
FOR DELETE
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY chatbot_select_records ON medical_records
FOR SELECT
USING (
    current_setting('app.current_user_role', true) = 'chatbot'
);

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

CREATE POLICY patient_select_appointments ON appointments
FOR SELECT
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY patient_insert_appointments ON appointments
FOR INSERT
WITH CHECK (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY patient_update_appointments ON appointments
FOR UPDATE
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
)
WITH CHECK (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY patient_delete_appointments ON appointments
FOR DELETE
USING (
    patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

CREATE POLICY doctor_select_appointments ON appointments
FOR SELECT
USING (
    doctor_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid
);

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

-- Logging
DO $$
BEGIN
    RAISE NOTICE '✅ RLS policies created successfully';
    RAISE NOTICE '🔒 Total policies: %', (
        SELECT COUNT(*) FROM pg_policies
    );
END$$;

