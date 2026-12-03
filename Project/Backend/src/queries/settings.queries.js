const getProfile = async (client, userId) => {
  const sql = `
    SELECT u.id, u.full_name, u.phone, u.date_of_birth, u.profile_photo,
           u.email, u.role, u.specialization_id,
           u.is_active, u.created_at,
           dp.bio, dp.career_start_date, EXTRACT(YEAR FROM AGE(CURRENT_DATE, dp.career_start_date)) AS years_of_experience, dp.consultation_fee, dp.clinic_address
    FROM users u
    LEFT JOIN doctor_profiles dp ON u.id = dp.doctor_id AND u.role = 'doctor'
    WHERE u.id = $1 AND u.is_deleted = FALSE
  `;
  const result = await client.query(sql, [userId]);
  return result.rows[0] || null;
};

const updateProfile = async (client, userId, data) => {
  const { full_name, phone, date_of_birth, profile_photo, bio, career_start_date, consultation_fee, clinic_address, role } = data;
  const sql = `
    UPDATE v_user_profile
    SET full_name     = COALESCE($1, full_name),
        phone         = COALESCE($2, phone),
        date_of_birth = COALESCE($3, date_of_birth)
    WHERE id = $4
    RETURNING *
  `;
  const result = await client.query(sql, [full_name || null, phone || null, date_of_birth || null, userId]);
  
  if (profile_photo !== undefined) {
    const photoSql = `UPDATE users SET profile_photo = $1 WHERE id = $2`;
    await client.query(photoSql, [profile_photo, userId]);
  }

  if (role === 'doctor') {
    const dpSql = `
      INSERT INTO doctor_profiles (doctor_id, bio, career_start_date, consultation_fee, clinic_address)
      VALUES ($1, $2, $3, $4, $5)
      ON CONFLICT (doctor_id) DO UPDATE
      SET bio = COALESCE(EXCLUDED.bio, doctor_profiles.bio),
          career_start_date = COALESCE(EXCLUDED.career_start_date, doctor_profiles.career_start_date),
          consultation_fee = COALESCE(EXCLUDED.consultation_fee, doctor_profiles.consultation_fee),
          clinic_address = COALESCE(EXCLUDED.clinic_address, doctor_profiles.clinic_address),
          updated_at = NOW()
    `;
    await client.query(dpSql, [userId, bio || null, career_start_date || null, consultation_fee || null, clinic_address || null]);
  }
  
  return result.rows[0] || null;
};

const updatePassword = async (client, userId, hashedPassword) => {
  const sql = `UPDATE users SET password_hash = $1 WHERE id = $2`;
  await client.query(sql, [hashedPassword, userId]);
};

const getNotificationPrefs = async (client, userId) => {
  const sql = `
    SELECT message, is_read, created_at
    FROM notifications
    WHERE user_id = $1
    ORDER BY created_at DESC
    LIMIT 10
  `;
  const result = await client.query(sql, [userId]);
  return result.rows;
};

const getRecentActivity = async (client, userId) => {
  const sql = `
    SELECT table_name, operation, changed_at, row_data
    FROM audit_logs_all
    WHERE changed_by = $1
    ORDER BY changed_at DESC
    LIMIT 10
  `;
  const result = await client.query(sql, [userId]);
  return result.rows;
};

const getSpecializations = async (client) => {
  const result = await client.query('SELECT id, name FROM specializations ORDER BY name');
  return result.rows;
};

const softDeleteUser = async (client, userId) => {
  const sql = `
    UPDATE users
    SET is_deleted = TRUE, is_active = FALSE, updated_at = NOW()
    WHERE id = $1
    RETURNING id
  `;
  const result = await client.query(sql, [userId]);
  return result.rows[0] || null;
};

module.exports = {
  getProfile,
  updateProfile,
  updatePassword,
  getNotificationPrefs,
  getRecentActivity,
  getSpecializations,
  softDeleteUser,
};