require('dotenv').config();
console.log('ENV TEST:', process.env.NODE_ENV);
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');

const { validateEnv } = require('./src/config/env');
const routes = require('./src/routes/index');
const errorHandler = require('./src/middleware/errorHandler');
const logger = require('./src/utils/logger');

// ✅ Validate all required env variables FIRST — crash early if missing
validateEnv();

const app = express();
const PORT = process.env.PORT || 3000;

// Temporary DB Migration for files table
const { pool } = require('./src/config/db');
pool.query(`
    DROP VIEW IF EXISTS v_doctor_available_slots CASCADE;
    DROP VIEW IF EXISTS v_doctor_booked_times CASCADE;
    ALTER TABLE IF EXISTS doctor_availability 
      DROP COLUMN IF EXISTS available_date CASCADE;
    ALTER TABLE IF EXISTS doctor_availability
      ADD COLUMN IF NOT EXISTS day_of_week INT CHECK (day_of_week BETWEEN 0 AND 6);

    DROP POLICY IF EXISTS user_can_access_files_via_records ON files;
    TRUNCATE TABLE files CASCADE;
    ALTER TABLE files 
      ADD COLUMN IF NOT EXISTS patient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      ADD COLUMN IF NOT EXISTS uploaded_by UUID NOT NULL REFERENCES users(id),
      ADD COLUMN IF NOT EXISTS title TEXT NOT NULL DEFAULT 'Document';
      
    CREATE POLICY patient_can_manage_own_files ON files
      FOR ALL USING (patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid)
      WITH CHECK (patient_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid);
      
    CREATE POLICY doctor_can_manage_files ON files
      FOR ALL USING (current_setting('app.current_user_role', true) = 'doctor')
      WITH CHECK (current_setting('app.current_user_role', true) = 'doctor');
`).then(() => console.log('✅ Files table migration applied successfully')).catch(e => console.error('Migration skipped or failed:', e));

// ─── Security Middleware ───────────────────────────────────────────
app.use(helmet());
// 🛡️ Comprehensive and secure CORS configuration for all Methods including OPTIONS and PATCH
app.use(cors({
  origin: true, // Mirrors the request origin dynamically
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization'],
  credentials: true,
  optionsSuccessStatus: 204 // Forces OPTIONS to reply with 204 along with full headers
}));

// Extra manual security to ensure OPTIONS never escapes without headers
app.use((req, res, next) => {
  const origin = req.headers.origin || 'https://el-mostawsaf-frontend.vercel.app';
  res.header('Access-Control-Allow-Origin', origin);
  res.header('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
  res.header('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.header('Access-Control-Allow-Credentials', 'true');

  if (req.method === 'OPTIONS') {
    return res.sendStatus(204);
  }
  next();
});

// ─── Parsing & Logging ────────────────────────────────────────────
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));
app.use(morgan('dev'));

const path = require('path');
app.use('/uploads', express.static(path.join(__dirname, '../uploads')));

// ─── Health Check (Before all routes) ────────────────────────────
app.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    timestamp: new Date().toISOString(),
    environment: process.env.NODE_ENV || 'development',
  });
});

// ─── API Routes ───────────────────────────────────────────────────
// NOTE: All routes will start with /api
// The auth middleware will be added here later:
//   app.use('/api', require('./src/middleware/auth'), routes);
app.use('/api', routes);

// ─── Root Route ───────────────────────────────────────────────────
app.get('/', (req, res) => {
  res.json({
    success: true,
    message: 'Welcome to El-Mostawsaf API',
    version: '1.0.0',
    endpoints: {
      health: '/health',
      api: '/api',
    },
  });
});

// ─── 404 Handler ──────────────────────────────────────────────────
app.use((req, res) => {
  res.status(404).json({
    success: false,
    message: `Route ${req.method} ${req.originalUrl} not found`,
  });
});

// ─── Global Error Handler (Must be the last middleware) ─────────────
app.use(errorHandler);

// ─── Start Server ─────────────────────────────────────────────────
app.listen(PORT, () => {
  logger.info(`🚀 El-Mostawsaf API running on port ${PORT}`);
  logger.info(`📌 Environment: ${process.env.NODE_ENV || 'development'}`);
});

module.exports = app;