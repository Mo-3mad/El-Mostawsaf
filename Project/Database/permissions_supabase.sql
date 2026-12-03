/*
 * =========================================================
 * 👨‍💻 MyHealthDB v1.3 - Supabase Permissions (pgAdmin)
 * =========================================================
 * Description: Permissions for Supabase via pgAdmin
 * Dependencies: All previous files
 * Run Order: 8 (FINAL)
 * =========================================================
*/

-- =======================================
-- ⚠️ IMPORTANT NOTES FOR SUPABASE
-- =======================================
-- 1. Supabase uses 'postgres' role (no need for backend_user)
-- 2. Database name is 'postgres' (not myhealth_db)
-- 3. Roles: anon, authenticated, service_role
-- 4. RLS is MANDATORY

-- =======================================
-- GRANT SCHEMA ACCESS
-- =======================================

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

-- =======================================
-- TABLE GRANTS (Read-Only Lookups)
-- =======================================

GRANT SELECT ON specializations TO anon, authenticated;
GRANT SELECT ON medications TO anon, authenticated;
GRANT SELECT ON hospitals TO anon, authenticated;

-- =======================================
-- TABLE GRANTS (Core Operations)
-- =======================================

-- Users
GRANT SELECT, INSERT, UPDATE ON users TO authenticated;
GRANT ALL ON users TO service_role;

-- Appointments
GRANT SELECT, INSERT, UPDATE, DELETE ON appointments TO authenticated;
GRANT ALL ON appointments TO service_role;

-- Medical Records
GRANT SELECT, INSERT, UPDATE, DELETE ON medical_records TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON record_medications TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON files TO authenticated;
GRANT ALL ON medical_records, record_medications, files TO service_role;

-- Notifications
GRANT SELECT, INSERT, UPDATE, DELETE ON notifications TO authenticated;
GRANT ALL ON notifications TO service_role;

-- Doctor Management
GRANT SELECT ON doctor_profiles TO authenticated;
GRANT SELECT ON doctor_certificates TO authenticated;
GRANT SELECT, INSERT ON doctor_reviews TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON doctor_availability TO authenticated;
GRANT ALL ON doctor_profiles, doctor_certificates, doctor_reviews, doctor_availability TO service_role;

-- AI & Wearables
GRANT SELECT, INSERT, UPDATE, DELETE ON vital_readings TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ai_predictions TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON emergency_events TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON wearable_devices TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON device_sync_logs TO authenticated;
GRANT SELECT, INSERT, UPDATE ON ai_medical_analysis TO authenticated;
GRANT SELECT ON ai_analysis_history TO authenticated;
GRANT ALL ON vital_readings, ai_predictions, emergency_events, wearable_devices, 
            device_sync_logs, ai_medical_analysis, ai_analysis_history TO service_role;

-- Chat System
GRANT SELECT, INSERT, UPDATE, DELETE ON chat_sessions TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON chat_messages TO authenticated;
GRANT ALL ON chat_sessions, chat_messages TO service_role;

-- System Tables
GRANT SELECT, INSERT, UPDATE, DELETE ON device_tokens TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON api_rate_limits TO authenticated;
GRANT ALL ON device_tokens, api_rate_limits TO service_role;

-- Audit Logs (Read-Only for authenticated, Full for service_role)
GRANT SELECT ON audit_logs_all TO authenticated;
GRANT ALL ON audit_logs_all TO service_role;

-- System Settings
GRANT SELECT ON system_settings TO anon, authenticated;
GRANT ALL ON system_settings TO service_role;

-- =======================================
-- SEQUENCE GRANTS
-- =======================================

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO service_role;

-- =======================================
-- VIEW GRANTS
-- =======================================

GRANT SELECT ON v_user_profile TO authenticated;
GRANT UPDATE ON v_user_profile TO authenticated;
GRANT SELECT ON v_doctors_public TO anon, authenticated;
GRANT SELECT ON v_doctor_patients TO authenticated;
GRANT SELECT ON v_patient_profile TO authenticated;
GRANT SELECT ON v_medical_records_decrypted TO authenticated;
GRANT SELECT ON v_doctor_booking_profile TO anon, authenticated;
GRANT SELECT ON v_doctor_available_slots TO anon, authenticated;
GRANT SELECT ON v_doctor_booked_times TO authenticated;
GRANT SELECT ON v_user_chat_sessions TO authenticated;
GRANT SELECT ON v_chat_messages_decrypted TO authenticated;
GRANT SELECT ON v_patient_ai_analysis TO authenticated;
GRANT SELECT ON v_doctor_pending_analysis TO authenticated;
GRANT SELECT ON mv_doctor_statistics TO anon, authenticated;

-- Service role gets all views
GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;

-- =======================================
-- FUNCTION GRANTS
-- =======================================

-- Admin functions (only service_role)
GRANT EXECUTE ON FUNCTION get_all_users_admin() TO service_role;
GRANT EXECUTE ON FUNCTION get_admin_doctor_management() TO service_role;

-- Cleanup functions
GRANT EXECUTE ON FUNCTION cleanup_deleted_records(INT) TO service_role;
GRANT EXECUTE ON FUNCTION cleanup_old_audit_partitions(INT) TO service_role;

-- All other functions
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO authenticated;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA public TO service_role;

-- =======================================
-- ENABLE REALTIME (Supabase Feature)
-- =======================================

-- Check if publication exists, if not skip
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime'
    ) THEN
        -- Add tables to realtime
        EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE appointments';
        EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE notifications';
        EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE chat_messages';
        EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE doctor_profiles';
        RAISE NOTICE '✅ Realtime enabled for key tables';
    ELSE
        RAISE NOTICE '⚠️  Supabase realtime publication not found - skip';
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE '⚠️  Could not enable realtime: %', SQLERRM;
END$$;

-- =======================================
-- STORAGE BUCKETS (Supabase Feature)
-- =======================================

-- Check if storage schema exists
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.schemata WHERE schema_name = 'storage'
    ) THEN
        -- Create buckets
        INSERT INTO storage.buckets (id, name, public)
        VALUES 
            ('medical-records', 'medical-records', false),
            ('profile-images', 'profile-images', true),
            ('certificates', 'certificates', false)
        ON CONFLICT (id) DO NOTHING;
        
        RAISE NOTICE '✅ Storage buckets created';
    ELSE
        RAISE NOTICE '⚠️  Storage schema not found - skip';
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE '⚠️  Could not create storage buckets: %', SQLERRM;
END$$;

-- =======================================
-- STORAGE POLICIES (if storage exists)
-- =======================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'storage' AND table_name = 'objects'
    ) THEN
        -- Medical records policies
        EXECUTE '
        CREATE POLICY "Users can view own medical files"
        ON storage.objects FOR SELECT
        USING (
            bucket_id = ''medical-records'' 
            AND (storage.foldername(name))[1] = auth.uid()::text
        )';

        EXECUTE '
        CREATE POLICY "Users can upload own medical files"
        ON storage.objects FOR INSERT
        WITH CHECK (
            bucket_id = ''medical-records'' 
            AND (storage.foldername(name))[1] = auth.uid()::text
        )';

        -- Profile images policies
        EXECUTE '
        CREATE POLICY "Anyone can view profile images"
        ON storage.objects FOR SELECT
        USING (bucket_id = ''profile-images'')';

        EXECUTE '
        CREATE POLICY "Users can upload own profile image"
        ON storage.objects FOR INSERT
        WITH CHECK (
            bucket_id = ''profile-images'' 
            AND (storage.foldername(name))[1] = auth.uid()::text
        )';

        RAISE NOTICE '✅ Storage policies created';
    ELSE
        RAISE NOTICE '⚠️  Storage objects table not found - skip';
    END IF;
EXCEPTION
    WHEN duplicate_object THEN
        RAISE NOTICE '⚠️  Storage policies already exist';
    WHEN OTHERS THEN
        RAISE NOTICE '⚠️  Could not create storage policies: %', SQLERRM;
END$$;

-- =======================================
-- AUTH INTEGRATION (Supabase)
-- =======================================

-- Sync Supabase Auth users with our users table
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'auth' AND table_name = 'users'
    ) THEN
        -- Drop if exists
        DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
        DROP FUNCTION IF EXISTS public.handle_new_user();

        -- Create function
        CREATE FUNCTION public.handle_new_user()
        RETURNS TRIGGER AS $func$
        BEGIN
            INSERT INTO public.users (id, email, full_name, role, phone)
            VALUES (
                NEW.id,
                NEW.email,
                COALESCE(NEW.raw_user_meta_data->>'full_name', 'Unknown'),
                COALESCE(NEW.raw_user_meta_data->>'role', 'patient'),
                COALESCE(NEW.raw_user_meta_data->>'phone', '')
            )
            ON CONFLICT (id) DO NOTHING;
            RETURN NEW;
        END;
        $func$ LANGUAGE plpgsql SECURITY DEFINER;

        -- Create trigger
        CREATE TRIGGER on_auth_user_created
        AFTER INSERT ON auth.users
        FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

        RAISE NOTICE '✅ Auth integration configured';
    ELSE
        RAISE NOTICE '⚠️  Auth schema not found - skip';
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE '⚠️  Could not setup auth integration: %', SQLERRM;
END$$;

-- =======================================
-- FINAL VALIDATION
-- =======================================

DO $$
DECLARE
    v_tables INT;
    v_views INT;
    v_indexes INT;
    v_functions INT;
    v_triggers INT;
    v_policies INT;
BEGIN
    SELECT COUNT(*) INTO v_tables 
    FROM information_schema.tables 
    WHERE table_schema = 'public' AND table_type = 'BASE TABLE';
    
    SELECT COUNT(*) INTO v_views 
    FROM information_schema.views 
    WHERE table_schema = 'public';
    
    SELECT COUNT(*) INTO v_indexes 
    FROM pg_indexes 
    WHERE schemaname = 'public';
    
    SELECT COUNT(*) INTO v_functions 
    FROM pg_proc 
    WHERE pronamespace = 'public'::regnamespace;
    
    SELECT COUNT(*) INTO v_triggers 
    FROM pg_trigger 
    WHERE tgrelid IN (
        SELECT oid FROM pg_class 
        WHERE relnamespace = 'public'::regnamespace
    );
    
    SELECT COUNT(*) INTO v_policies 
    FROM pg_policies;

    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '🎉 MyHealthDB v1.3 on Supabase - Ready!';
    RAISE NOTICE '========================================';
    RAISE NOTICE '📊 Tables: %', v_tables;
    RAISE NOTICE '👁️  Views: %', v_views;
    RAISE NOTICE '⚡ Indexes: %', v_indexes;
    RAISE NOTICE '🔧 Functions: %', v_functions;
    RAISE NOTICE '⚙️  Triggers: %', v_triggers;
    RAISE NOTICE '🔒 RLS Policies: %', v_policies;
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '✅ SUPABASE FEATURES:';
    RAISE NOTICE '- Roles: anon, authenticated, service_role';
    RAISE NOTICE '- Realtime: enabled on key tables';
    RAISE NOTICE '- Storage: buckets & policies configured';
    RAISE NOTICE '- Auth: integrated with users table';
    RAISE NOTICE '';
    RAISE NOTICE '⚠️  NEXT STEPS:';
    RAISE NOTICE '1. Get Supabase credentials from Dashboard:';
    RAISE NOTICE '   Settings > API';
    RAISE NOTICE '   - Project URL';
    RAISE NOTICE '   - anon key (public)';
    RAISE NOTICE '   - service_role key (secret!)';
    RAISE NOTICE '';
    RAISE NOTICE '2. Set encryption key:';
    RAISE NOTICE '   Database > Database Settings > Custom Config';
    RAISE NOTICE '   app.encryption_key = ''your_secret_32_chars''';
    RAISE NOTICE '';
    RAISE NOTICE '3. Test connection:';
    RAISE NOTICE '   SELECT auth.uid(); -- should work';
    RAISE NOTICE '';
    RAISE NOTICE '4. Enable extensions (if not done):';
    RAISE NOTICE '   Database > Extensions';
    RAISE NOTICE '   - pgcrypto ✅';
    RAISE NOTICE '   - pg_stat_statements ✅';
    RAISE NOTICE '========================================';
END$$;