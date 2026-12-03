const bcrypt = require('bcryptjs');

const createUser = async (client, data) => {
  const { full_name, email, phone, password, role, specialization_id, career_start_date, consultation_fee, profile_photo } = data;

  const sql = `
    INSERT INTO users 
      (full_name, email, phone, password_hash, role, specialization_id, profile_photo)
    VALUES ($1, $2, $3, $4, $5, $6, $7)
    RETURNING id, full_name, email, phone, role, date_of_birth, profile_photo, is_2fa_enabled, created_at
  `;

  const result = await client.query(sql, [
    full_name,
    email || null,
    phone,
    password,
    role,
    specialization_id || null,
    profile_photo || null,
  ]);

  const user = result.rows[0];

  if (role === 'doctor') {
    const profileSql = `
      INSERT INTO doctor_profiles (doctor_id, career_start_date, consultation_fee)
      VALUES ($1, $2, $3)
    `;
    await client.query(profileSql, [
      user.id,
      career_start_date || null,
      consultation_fee || 0.00
    ]);
  }

  return user;
};

const verifyPassword = async (client, emailOrPhone, password) => {
  const sql = `
    SELECT 
      id, full_name, email, phone, role,
      password_hash, specialization_id, date_of_birth, profile_photo,
      is_active, is_deleted, is_2fa_enabled
    FROM users
    WHERE (LOWER(email) = LOWER($1) OR phone = $1)
      AND is_deleted = FALSE
      AND is_active  = TRUE
  `;

  const result = await client.query(sql, [emailOrPhone]);
  const user = result.rows[0];
  if (!user) return null;

  const isValid = await bcrypt.compare(password, user.password_hash);
  if (!isValid) return null;

  return user;
};

const checkUserExists = async (client, email, phone) => {
  const sql = `
    SELECT id FROM users
    WHERE phone = $1
    ${email ? 'OR LOWER(email) = LOWER($2)' : ''}
  `;
  const params = email ? [phone, email] : [phone];
  const result = await client.query(sql, params);
  return result.rows.length > 0;
};
const savePasswordResetOtp = async (client, email, otp, expiresAt) => {
  // First delete any existing OTP for this email
  await client.query('DELETE FROM password_resets WHERE LOWER(email) = LOWER($1)', [email]);
  
  const sql = `
    INSERT INTO password_resets (email, otp_code, expires_at)
    VALUES ($1, $2, $3)
  `;
  await client.query(sql, [email.toLowerCase(), otp, expiresAt]);
};

const verifyPasswordResetOtp = async (client, email, otp) => {
  const sql = `
    SELECT * FROM password_resets
    WHERE LOWER(email) = LOWER($1) AND otp_code = $2 AND expires_at > NOW()
  `;
  const result = await client.query(sql, [email, otp]);
  return result.rows.length > 0;
};

const updateUserPassword = async (client, email, newPasswordHash) => {
  const sql = `
    UPDATE users
    SET password_hash = $1
    WHERE LOWER(email) = LOWER($2)
  `;
  await client.query(sql, [newPasswordHash, email]);
  
  // Clean up the OTP after successful password reset
  await client.query('DELETE FROM password_resets WHERE LOWER(email) = LOWER($1)', [email]);
};

const getUserByEmail = async (client, email) => {
  const sql = `
    SELECT 
      id, email, full_name, phone, is_2fa_enabled,
      role, specialization_id, date_of_birth, profile_photo
    FROM users
    WHERE LOWER(email) = LOWER($1) AND is_deleted = FALSE AND is_active = TRUE
  `;
  const result = await client.query(sql, [email]);
  return result.rows[0];
};

module.exports = { createUser, verifyPassword, checkUserExists, savePasswordResetOtp, verifyPasswordResetOtp, updateUserPassword, getUserByEmail };