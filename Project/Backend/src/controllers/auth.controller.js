const jwt        = require('jsonwebtoken');
const bcrypt     = require('bcryptjs');
const { pool }   = require('../config/db');
const queries    = require('../queries/auth.queries');
const { success, error } = require('../utils/apiResponse');
const asyncHandler = require('../middleware/asyncHandler');
const { sendEmail } = require('../utils/email');

function generateToken(user) {
  return jwt.sign(
    { id: user.id, role: user.role, email: user.email },
    process.env.JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }
  );
}

// ─── POST /api/auth/register-init ──────────────────────────────
const registerInit = asyncHandler(async (req, res) => {
  const { email, phone } = req.body;
  if (!email || !phone) {
    return error(res, 'email and phone are required', 400);
  }

  const normalizedEmail = email.toLowerCase().trim();

  const client = await pool.connect();
  try {
    const exists = await queries.checkUserExists(client, normalizedEmail, phone);
    if (exists) {
      return error(res, 'Phone or email already registered', 409);
    }

    // Generate 6-digit OTP
    const otp = Math.floor(100000 + Math.random() * 900000).toString();
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000); // 15 mins

    await queries.savePasswordResetOtp(client, normalizedEmail, otp, expiresAt);

    // Send real email using nodemailer
    const subject = 'El Mostawsaf - Registration OTP';
    const text = `Hello,\n\nYou have requested to register an account.\nYour OTP code is: ${otp}\n\nThis code will expire in 15 minutes.\nIf you did not request this, please ignore this email.\n\nBest regards,\nEl Mostawsaf Team`;
    
    const emailSent = await sendEmail(normalizedEmail, subject, text);

    if (!emailSent) {
      console.error(`[EMAIL FAILED] Failed to send registration OTP to: ${normalizedEmail}`);
    } else {
      console.log(`[EMAIL SENT] To: ${normalizedEmail} | Registration OTP: ${otp}`);
    }

    return success(res, { status: 'otp_sent', requires_verification: true }, 'OTP has been sent to your email.');
  } finally {
    client.release();
  }
});

// ─── POST /api/auth/register ──────────────────────────────────
const register = asyncHandler(async (req, res) => {
  const { full_name, email, phone, password, role, specialization_id, career_start_date, consultation_fee, profile_photo, otp } = req.body;

  if (!full_name || !phone || !password || !role || !email || !otp) {
    return error(res, 'full_name, email, phone, password, role and otp are required', 400);
  }

  const normalizedEmail = email.toLowerCase().trim();

  const VALID_ROLES = ['patient', 'doctor', 'admin'];
  if (!VALID_ROLES.includes(role)) {
    return error(res, 'Role must be patient, doctor, or admin', 400);
  }

  if (password.length < 8) {
    return error(res, 'Password must be at least 8 characters', 400);
  }

  if (role === 'doctor' && !specialization_id) {
    return error(res, 'specialization_id is required for doctors', 400);
  }

  const client = await pool.connect();
  try {
    await client.query('BEGIN');

    // Set encryption key for DB triggers
    if (process.env.DB_ENCRYPTION_KEY) {
      await client.query(`SET LOCAL app.encryption_key = '${process.env.DB_ENCRYPTION_KEY}'`);
    }

    // Verify OTP
    const isValidOtp = await queries.verifyPasswordResetOtp(client, normalizedEmail, otp);
    if (!isValidOtp) {
      await client.query('ROLLBACK');
      return error(res, 'Invalid or expired OTP', 400);
    }

    // Ensure does not exist
    const exists = await queries.checkUserExists(client, normalizedEmail, phone);
    if (exists) {
      await client.query('ROLLBACK');
      return error(res, 'Phone or email already registered', 409);
    }

    // Hash the password with bcrypt
    const hashedPassword = await bcrypt.hash(password, 12);

    const user = await queries.createUser(client, {
      full_name,
      email:            normalizedEmail || null,
      phone,
      password:         hashedPassword,
      role,
      specialization_id,
      career_start_date,
      consultation_fee,
      profile_photo
    });

    // Cleanup OTP after successful registration
    await client.query('DELETE FROM password_resets WHERE LOWER(email) = LOWER($1)', [normalizedEmail]);

    await client.query('COMMIT');

    const token = generateToken(user);

    return success(res, {
      token,
      user: {
        id:            user.id,
        name:          user.full_name,
        email:         user.email,
        phone:         user.phone,
        role:          user.role,
        date_of_birth: user.date_of_birth,
        profile_photo: user.profile_photo,
        is_2fa_enabled: user.is_2fa_enabled,
      }
    }, 'Registration successful', 201);

  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
});

// ─── POST /api/auth/login ─────────────────────────────────────
const login = asyncHandler(async (req, res) => {
  const { email, phone, password } = req.body;

  let emailOrPhone = email || phone;
  if (emailOrPhone) {
    emailOrPhone = emailOrPhone.trim();
    if (emailOrPhone.includes('@')) {
      emailOrPhone = emailOrPhone.toLowerCase();
    }
  }

  if (!emailOrPhone || !password) {
    return error(res, 'email or phone and password are required', 400);
  }

  const client = await pool.connect();
  try {
    // First check if user exists by email or phone
    const exists = await queries.checkUserExists(client, emailOrPhone, emailOrPhone);
    if (!exists) {
      return error(res, 'Email not found in our database', 404);
    }

    const user = await queries.verifyPassword(client, emailOrPhone, password);

    if (!user) {
      return error(res, 'Invalid password', 401);
    }

    if (!user.is_2fa_enabled) {
      const token = generateToken(user);
      return success(res, {
        token,
        user: {
          id:            user.id,
          name:          user.full_name,
          email:         user.email,
          phone:         user.phone,
          role:          user.role,
          date_of_birth: user.date_of_birth,
          profile_photo: user.profile_photo,
          is_2fa_enabled: user.is_2fa_enabled,
        }
      }, 'Login successful');
    }

    // 2FA: Generate OTP and send email instead of returning token directly
    // Ensure we have user email for 2FA
    if (!user.email) {
      return error(res, 'User email not found for 2FA', 400);
    }

    // Generate 6-digit OTP
    const otp = Math.floor(100000 + Math.random() * 900000).toString();
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000); // 15 mins

    await queries.savePasswordResetOtp(client, user.email, otp, expiresAt);

    // Send real email using nodemailer
    const subject = 'El Mostawsaf - Login 2FA OTP';
    const text = `Hello ${user.full_name},\n\nYou are attempting to log in.\nYour 2FA OTP code is: ${otp}\n\nThis code will expire in 15 minutes.\nIf you did not request this, please change your password immediately.\n\nBest regards,\nEl Mostawsaf Team`;
    
    const emailSent = await sendEmail(user.email, subject, text);

    if (!emailSent) {
      console.error(`[EMAIL FAILED] Failed to send 2FA OTP to: ${user.email}`);
    } else {
      console.log(`[EMAIL SENT] To: ${user.email} | 2FA OTP: ${otp}`);
    }

    return success(res, {
      requires_2fa: true,
      email: user.email,
    }, '2FA OTP sent to your email.');

  } finally {
    client.release();
  }
});

// ─── POST /api/auth/verify-login ──────────────────────────────
const verifyLogin = asyncHandler(async (req, res) => {
  const { email, otp } = req.body;
  if (!email || !otp) {
    return error(res, 'Email and OTP are required', 400);
  }

  const normalizedEmail = email.toLowerCase().trim();

  const client = await pool.connect();
  try {
    const isValid = await queries.verifyPasswordResetOtp(client, normalizedEmail, otp);
    if (!isValid) {
      return error(res, 'Invalid or expired OTP', 400);
    }

    const user = await queries.getUserByEmail(client, normalizedEmail);
    if (!user) {
      return error(res, 'User not found', 404);
    }

    // Cleanup OTP after successful verification
    await client.query('DELETE FROM password_resets WHERE LOWER(email) = LOWER($1)', [normalizedEmail]);

    const token = generateToken(user);

    return success(res, {
      token,
      user: {
        id:                user.id,
        name:              user.full_name,
        email:             user.email,
        phone:             user.phone,
        role:              user.role,
        specialization_id: user.specialization_id,
        date_of_birth:     user.date_of_birth,
        profile_photo:     user.profile_photo,
        is_2fa_enabled:    user.is_2fa_enabled,
      }
    }, 'Login successful');

  } finally {
    client.release();
  }
});

// ─── GET /api/auth/me ─────────────────────────────────────────
const getMe = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const { runWithRLS } = require('../config/db');

  const user = await runWithRLS(id, role, async (client) => {
    const sql = `
      SELECT id, full_name, email, phone, role, date_of_birth, profile_photo, is_2fa_enabled, created_at
      FROM users
      WHERE id = $1 AND is_deleted = FALSE
    `;
    const result = await client.query(sql, [id]);
    return result.rows[0];
  });

  if (!user) {
    return error(res, 'User not found', 404);
  }

  return success(res, {
    user: {
      id:            user.id,
      name:          user.full_name,
      email:         user.email,
      phone:         user.phone,
      role:          user.role,
      date_of_birth: user.date_of_birth,
      profile_photo: user.profile_photo,
      is_2fa_enabled: user.is_2fa_enabled,
    }
  });
});

// ─── POST /api/auth/forgot-password ───────────────────────────
const forgotPassword = asyncHandler(async (req, res) => {
  const { email } = req.body;
  if (!email) {
    return error(res, 'Email is required', 400);
  }

  const normalizedEmail = email.toLowerCase().trim();

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const user = await queries.getUserByEmail(client, normalizedEmail);
    if (!user) {
      await client.query('ROLLBACK');
      return error(res, 'Email not found in our database', 404);
    }

    // Generate 6-digit OTP
    const otp = Math.floor(100000 + Math.random() * 900000).toString();
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000); // 15 mins

    await queries.savePasswordResetOtp(client, normalizedEmail, otp, expiresAt);

    // Send real email using nodemailer
    const subject = 'El Mostawsaf - Password Reset OTP';
    const text = `Hello,\n\nYou have requested to reset your password.\nYour OTP code is: ${otp}\n\nThis code will expire in 15 minutes.\nIf you did not request this, please ignore this email.\n\nBest regards,\nEl Mostawsaf Team`;
    
    const emailSent = await sendEmail(normalizedEmail, subject, text);

    if (!emailSent) {
      console.error(`[EMAIL FAILED] Failed to send OTP to: ${normalizedEmail}`);
      // Still return success to avoid leaking if user exists, but maybe log it.
    } else {
      console.log(`[EMAIL SENT] To: ${normalizedEmail} | OTP: ${otp}`);
    }
    
    await client.query('COMMIT');
    return success(res, null, 'If this email is registered, an OTP has been sent.');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
});

// ─── POST /api/auth/verify-otp ────────────────────────────────
const verifyOtp = asyncHandler(async (req, res) => {
  const { email, otp } = req.body;
  if (!email || !otp) {
    return error(res, 'Email and OTP are required', 400);
  }

  const normalizedEmail = email.toLowerCase().trim();

  const client = await pool.connect();
  try {
    const isValid = await queries.verifyPasswordResetOtp(client, normalizedEmail, otp);
    if (!isValid) {
      return error(res, 'Invalid or expired OTP', 400);
    }
    return success(res, null, 'OTP verified successfully');
  } finally {
    client.release();
  }
});

// ─── POST /api/auth/reset-password ────────────────────────────
const resetPassword = asyncHandler(async (req, res) => {
  const { email, otp, new_password } = req.body;
  if (!email || !otp || !new_password) {
    return error(res, 'Email, OTP, and new_password are required', 400);
  }

  const normalizedEmail = email.toLowerCase().trim();
  
  if (new_password.length < 8) {
    return error(res, 'Password must be at least 8 characters', 400);
  }

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    
    // Set encryption key for DB triggers that fire on UPDATE users
    if (process.env.DB_ENCRYPTION_KEY) {
      await client.query(`SET LOCAL app.encryption_key = '${process.env.DB_ENCRYPTION_KEY}'`);
    }

    const isValid = await queries.verifyPasswordResetOtp(client, normalizedEmail, otp);
    if (!isValid) {
      await client.query('ROLLBACK');
      return error(res, 'Invalid or expired OTP', 400);
    }

    // Force new_password to be a string to avoid bcrypt "Illegal argument" error
    // in case the payload parses it as a number when it contains only digits.
    const passwordString = String(new_password);
    const hashedPassword = await bcrypt.hash(passwordString, 12);
    await queries.updateUserPassword(client, normalizedEmail, hashedPassword);
    
    await client.query('COMMIT');
    return success(res, null, 'Password reset successfully');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
});

// ─── POST /api/auth/toggle-2fa ────────────────────────────────
const toggle2FA = asyncHandler(async (req, res) => {
  const { is_2fa_enabled } = req.body;
  const { id } = req.user;

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query(`SET LOCAL app.encryption_key = '${process.env.DB_ENCRYPTION_KEY}'`);
    await client.query(
      'UPDATE users SET is_2fa_enabled = $1 WHERE id = $2',
      [!!is_2fa_enabled, id]
    );
    await client.query('COMMIT');
    return success(res, { is_2fa_enabled }, '2FA status updated successfully');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
});

// ─── POST /api/auth/send-2fa-setup-otp ────────────────────────
const send2FASetupOtp = asyncHandler(async (req, res) => {
  const { email } = req.user;
  if (!email) return error(res, 'User email not found', 400);

  const client = await pool.connect();
  try {
    const otp = Math.floor(100000 + Math.random() * 900000).toString();
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000); // 15 mins

    await queries.savePasswordResetOtp(client, email, otp, expiresAt);

    const subject = 'El Mostawsaf - 2-Step Verification Setup';
    const text = `Hello,\n\nYou requested to enable 2-Step Verification.\nYour OTP code is: ${otp}\n\nThis code will expire in 15 minutes.\nIf you did not request this, please ignore this email.\n\nBest regards,\nEl Mostawsaf Team`;
    
    await sendEmail(email, subject, text);
    
    return success(res, null, 'OTP sent successfully');
  } finally {
    client.release();
  }
});

// ─── POST /api/auth/verify-2fa-setup-otp ──────────────────────
const verify2FASetupOtp = asyncHandler(async (req, res) => {
  const { otp } = req.body;
  const { id, email } = req.user;
  
  if (!otp) return error(res, 'OTP is required', 400);

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    
    const isValid = await queries.verifyPasswordResetOtp(client, email, otp);
    if (!isValid) {
      await client.query('ROLLBACK');
      return error(res, 'Invalid or expired OTP', 400);
    }

    if (process.env.DB_ENCRYPTION_KEY) {
      await client.query(`SET LOCAL app.encryption_key = '${process.env.DB_ENCRYPTION_KEY}'`);
    }

    await client.query(
      'UPDATE users SET is_2fa_enabled = true WHERE id = $1',
      [id]
    );

    await client.query('COMMIT');
    return success(res, { is_2fa_enabled: true }, '2-Step Verification enabled successfully');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
});

module.exports = {
  registerInit,
  register,
  login,
  verifyLogin,
  getMe,
  forgotPassword,
  verifyOtp,
  resetPassword,
  getMe,
  toggle2FA,
  send2FASetupOtp,
  verify2FASetupOtp
};