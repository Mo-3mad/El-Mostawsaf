require('dotenv').config();
const { Pool } = require('pg');
const logger   = require('../utils/logger');

const pool = new Pool(
  process.env.DATABASE_URL
    ? {
        connectionString: process.env.DATABASE_URL,
        ssl: { rejectUnauthorized: false },
      }
    : {
        host:     process.env.DB_HOST,
        port:     parseInt(process.env.DB_PORT) || 5432,
        database: process.env.DB_NAME,
        user:     process.env.DB_USER,
        password: process.env.DB_PASSWORD,
        ssl:      false,
      }
);

pool.on('error', (err) => {
  logger.error('Unexpected DB pool error:', err);
});

async function runWithRLS(userId, userRole, queryFn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query(`SET LOCAL app.current_user_id = '${userId}'`);
    await client.query(`SET LOCAL app.current_user_role = '${userRole}'`);
    if (process.env.DB_ENCRYPTION_KEY) {
      await client.query(`SET LOCAL app.encryption_key = '${process.env.DB_ENCRYPTION_KEY}'`);
    }
    const result = await queryFn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

async function query(text, params) {
  return pool.query(text, params);
}

module.exports = { pool, query, runWithRLS };

// Auto-migrate appointment_type
pool.query(`
    ALTER TABLE appointments 
    ADD COLUMN appointment_type TEXT DEFAULT 'disclosure' 
    CHECK (appointment_type IN ('disclosure', 'consultation'));
`).catch(err => {
    // Ignore error if column already exists (42701)
    if (err.code !== '42701') console.error('Auto-migration error:', err);
});

// Auto-migrate password_resets table
pool.query(`
    CREATE TABLE IF NOT EXISTS password_resets (
        id SERIAL PRIMARY KEY,
        email VARCHAR(255) NOT NULL,
        otp_code VARCHAR(10) NOT NULL,
        expires_at TIMESTAMP NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
`).catch(err => {
    console.error('Password reset table creation error:', err);
});

// Auto-migrate wearables and analyses
pool.query(`
  CREATE TABLE IF NOT EXISTS wearable_readings (
      id SERIAL PRIMARY KEY,
      patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      session_id TEXT NOT NULL,
      temperature NUMERIC,
      steps INT,
      heart_rate INT,
      spo2 INT,
      sleep_score INT,
      timestamp TIMESTAMP WITH TIME ZONE NOT NULL,
      created_at TIMESTAMP DEFAULT NOW(),
      CONSTRAINT unique_session_timestamp UNIQUE (session_id, timestamp)
  );

  CREATE TABLE IF NOT EXISTS wearable_analyses (
      id SERIAL PRIMARY KEY,
      patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      session_id TEXT NOT NULL,
      analysis TEXT NOT NULL,
      created_at TIMESTAMP DEFAULT NOW()
  );

  ALTER TABLE wearable_readings ENABLE ROW LEVEL SECURITY;
  ALTER TABLE wearable_analyses ENABLE ROW LEVEL SECURITY;

  DROP POLICY IF EXISTS patient_can_manage_own_readings ON wearable_readings;
  CREATE POLICY patient_can_manage_own_readings ON wearable_readings
      FOR ALL USING (patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid)
      WITH CHECK (patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid);

  DROP POLICY IF EXISTS patient_can_manage_own_analyses ON wearable_analyses;
  CREATE POLICY patient_can_manage_own_analyses ON wearable_analyses
      FOR ALL USING (patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid)
      WITH CHECK (patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid);
`).then(() => {
  pool.query(`
    GRANT SELECT, INSERT, UPDATE, DELETE ON wearable_readings TO backend_user;
    GRANT SELECT, INSERT, UPDATE, DELETE ON wearable_analyses TO backend_user;
  `).catch(err => {
    // Ignore error if role does not exist
  });
}).catch(err => {
  console.error('Wearables auto-migration error:', err);
});

// Auto-migrate sync_ai_summary_from_chat function
pool.query(`
  CREATE OR REPLACE FUNCTION sync_ai_summary_from_chat()
  RETURNS TRIGGER AS $$
  DECLARE
      v_prev_user_id TEXT;
      v_prev_user_role TEXT;
  BEGIN
      IF (NEW.summary IS NULL OR TRIM(NEW.summary) = '') AND NEW.summary_encrypted IS NULL THEN
          v_prev_user_id := COALESCE(current_setting('app.current_user_id', true), '');
          v_prev_user_role := COALESCE(current_setting('app.current_user_role', true), '');
          PERFORM set_config('app.current_user_id', NEW.patient_id::text, true);
          PERFORM set_config('app.current_user_role', 'patient', true);
          NEW.summary := (
              SELECT content 
              FROM v_chat_messages_decrypted c 
              WHERE c.session_id = NEW.chat_session_id 
                AND c.role = 'model' 
              ORDER BY created_at DESC 
              LIMIT 1
          );
          PERFORM set_config('app.current_user_id', v_prev_user_id, true);
          PERFORM set_config('app.current_user_role', v_prev_user_role, true);
      END IF;
      RETURN NEW;
  END;
  $$ LANGUAGE plpgsql;
`).catch(err => {
  console.error('sync_ai_summary_from_chat function registration error:', err);
});

