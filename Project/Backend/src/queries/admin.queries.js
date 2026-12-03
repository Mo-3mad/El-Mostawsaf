// ─── 1. System Stats ──────────────────────────────────────────
const getSystemStats = async (client) => {
  const sql = `
    SELECT
      (SELECT COUNT(*) FROM users WHERE is_deleted = FALSE AND role = 'doctor')  AS total_doctors,
      (SELECT COUNT(*) FROM users WHERE is_deleted = FALSE AND role = 'patient') AS total_patients,
      (SELECT COUNT(*) FROM users WHERE is_deleted = FALSE AND role = 'admin')   AS total_admins,
      (SELECT COUNT(*) FROM appointments WHERE status = 'scheduled')             AS scheduled_appointments,
      (SELECT COUNT(*) FROM appointments WHERE status = 'completed')             AS completed_appointments,
      (SELECT COUNT(*) FROM appointments WHERE status = 'cancelled')             AS cancelled_appointments,
      (SELECT COUNT(*) FROM appointments)                                        AS total_appointments,
      (SELECT COUNT(*) FROM medical_records WHERE is_deleted = FALSE)            AS total_records,
      (SELECT COUNT(*) FROM notifications WHERE is_read = FALSE)                 AS unread_notifications,
      (SELECT COUNT(*) FROM specializations)                                     AS total_specializations
  `;
  const result = await client.query(sql);
  return result.rows[0];
};

// ─── 2. All Users ─────────────────────────────────────────────
const getAllUsers = async (client, filters = {}) => {
  const { role, is_deleted, search = '', limit = 50, offset = 0 } = filters;

  let conditions = [];
  if (is_deleted) {
    conditions.push('u.is_deleted = TRUE');
  } else {
    conditions.push('u.is_deleted = FALSE');
  }
  
  let params = [];
  let idx = 1;

  if (role) {
    conditions.push(`u.role = $${idx}`);
    params.push(role);
    idx++;
  }

  if (search) {
    conditions.push(`(u.full_name ILIKE $${idx} OR u.phone ILIKE $${idx} OR u.email ILIKE $${idx})`);
    params.push(`%${search}%`);
    idx++;
  }

  params.push(limit, offset);

  const sql = `
    SELECT
      u.id,
      u.full_name,
      u.email,
      u.phone,
      u.role,
      u.is_active,
      u.profile_photo,
      u.created_at,
      s.name AS specialization
    FROM users u
    LEFT JOIN specializations s ON s.id = u.specialization_id
    WHERE ${conditions.join(' AND ')}
    ORDER BY u.created_at DESC
    LIMIT $${idx} OFFSET $${idx + 1}
  `;

  const result = await client.query(sql, params);
  return result.rows;
};

// ─── 3. All Appointments ──────────────────────────────────────
const getAllAppointments = async (client, filters = {}) => {
  const { status, date, search = '', limit = 50, offset = 0 } = filters;

  let conditions = ['1=1'];
  let params = [];
  let idx = 1;

  if (status) {
    conditions.push(`a.status = $${idx}`);
    params.push(status);
    idx++;
  }

  if (date) {
    conditions.push(`a.appointment_time::date = $${idx}::date`);
    params.push(date);
    idx++;
  }

  if (search) {
    conditions.push(`(p.full_name ILIKE $${idx} OR p.phone ILIKE $${idx} OR d.full_name ILIKE $${idx})`);
    params.push(`%${search}%`);
    idx++;
  }

  params.push(limit, offset);

  const sql = `
    SELECT
      a.id,
      a.appointment_time,
      a.duration_minutes,
      a.status,
      a.notes,
      a.appointment_type,
      a.created_at,
      a.doctor_id,
      a.patient_id,
      d.full_name  AS doctor_name,
      d.profile_photo AS doctor_photo,
      p.full_name  AS patient_name,
      p.profile_photo AS patient_photo,
      p.phone      AS patient_phone
    FROM appointments a
    INNER JOIN users d ON d.id = a.doctor_id
    INNER JOIN users p ON p.id = a.patient_id
    WHERE ${conditions.join(' AND ')}
    ORDER BY ABS(EXTRACT(EPOCH FROM (a.appointment_time - NOW()))) ASC
    LIMIT $${idx} OFFSET $${idx + 1}
  `;

  const result = await client.query(sql, params);
  return result.rows;
};

// ─── 4. Toggle User Active ────────────────────────────────────
const toggleUserActive = async (client, userId) => {
  const sql = `
    UPDATE users
    SET is_active = NOT is_active, updated_at = NOW()
    WHERE id = $1 AND role != 'admin'
    RETURNING id, full_name, role, is_active
  `;
  const result = await client.query(sql, [userId]);
  return result.rows[0] || null;
};

// ─── 5. Recent Activity (Audit Logs) ─────────────────────────
const getRecentActivity = async (client) => {
  const sql = `
    SELECT
      a.table_name,
      a.operation,
      a.changed_at,
      u.full_name AS changed_by_name,
      u.role      AS changed_by_role
    FROM audit_logs_all a
    LEFT JOIN users u ON u.id = a.changed_by
    ORDER BY a.changed_at DESC
    LIMIT 20
  `;
  const result = await client.query(sql);
  return result.rows;
};

// ─── 6. System Settings ─────────────────────────────────────────
const getSettings = async (client) => {
  const sql = `SELECT key, value FROM system_settings`;
  const result = await client.query(sql);
  return result.rows;
};

const updateSetting = async (client, key, value) => {
  const sql = `
    INSERT INTO system_settings (key, value)
    VALUES ($1, $2)
    ON CONFLICT (key) DO UPDATE
    SET value = EXCLUDED.value, updated_at = NOW()
    RETURNING key, value
  `;
  const result = await client.query(sql, [key, value]);
  return result.rows[0];
};

// ─── 7. Admin Appointment Management ─────────────────────────────
const updateAppointmentStatus = async (client, appointmentId, status) => {
  const sql = `
    UPDATE appointments
    SET status = $1
    WHERE id = $2
    RETURNING *
  `;
  const result = await client.query(sql, [status, appointmentId]);
  return result.rows[0] || null;
};

const deleteAppointment = async (client, appointmentId) => {
  const sql = `
    DELETE FROM appointments
    WHERE id = $1
    RETURNING id
  `;
  const result = await client.query(sql, [appointmentId]);
  return result.rows[0] || null;
};

const rescheduleAppointment = async (client, appointmentId, appointmentTime, durationMinutes) => {
  const sql = `
    UPDATE appointments
    SET appointment_time = $1, duration_minutes = $2, updated_at = NOW()
    WHERE id = $3
    RETURNING *
  `;
  const result = await client.query(sql, [appointmentTime, durationMinutes, appointmentId]);
  return result.rows[0] || null;
};

// ─── 8. Admin User Management ──────────────────────────────
const deleteUser = async (client, userId) => {
  const sql = `
    UPDATE users
    SET is_deleted = TRUE, 
        is_active = FALSE, 
        full_name = 'Deleted Account',
        email = 'deleted_' || email || '_' || floor(random() * 100000)::text,
        phone = 'del_' || REPLACE(id::text, '-', ''),
        password_hash = '$2a$10$deletedaccountfakepasswordhashthisshouldbe60charactersx',
        profile_photo = NULL,
        updated_at = NOW()
    WHERE id = $1 AND role != 'admin'
    RETURNING id
  `;
  const result = await client.query(sql, [userId]);
  return result.rows[0] || null;
};

const restoreUser = async (client, userId, data) => {
  const sql = `
    UPDATE users
    SET is_deleted = FALSE, 
        is_active = TRUE, 
        full_name = $2,
        email = $3,
        phone = $4,
        password_hash = $5,
        updated_at = NOW()
    WHERE id = $1 AND role != 'admin' AND is_deleted = TRUE
    RETURNING id
  `;
  const result = await client.query(sql, [
    userId,
    data.full_name,
    data.email ? data.email.toLowerCase().trim() : data.email,
    data.phone,
    data.password_hash
  ]);
  return result.rows[0] || null;
};

const bcrypt = require('bcryptjs');

const updateUser = async (client, userId, data) => {
  const userFields = [];
  const userParams = [];
  let userIdx = 1;

  if (data.full_name !== undefined) {
    userFields.push(`full_name = $${userIdx++}`);
    userParams.push(data.full_name);
  }
  if (data.email !== undefined) {
    userFields.push(`email = $${userIdx++}`);
    userParams.push(data.email ? data.email.toLowerCase().trim() : data.email);
  }
  if (data.phone !== undefined) {
    userFields.push(`phone = $${userIdx++}`);
    userParams.push(data.phone);
  }
  if (data.specialization_id !== undefined) {
    userFields.push(`specialization_id = $${userIdx++}`);
    userParams.push(data.specialization_id);
  }
  if (data.date_of_birth !== undefined) {
    userFields.push(`date_of_birth = $${userIdx++}`);
    userParams.push(data.date_of_birth);
  }
  if (data.profile_photo !== undefined) {
    userFields.push(`profile_photo = $${userIdx++}`);
    userParams.push(data.profile_photo);
  }
  if (data.new_password) {
    const salt = await bcrypt.genSalt(10);
    const hashed = await bcrypt.hash(data.new_password, salt);
    userFields.push(`password_hash = $${userIdx++}`);
    userParams.push(hashed);
  }

  let updatedUser = null;

  if (userFields.length > 0) {
    userFields.push(`updated_at = NOW()`);
    userParams.push(userId);
    const sql = `
      UPDATE users
      SET ${userFields.join(', ')}
      WHERE id = $${userIdx}
      RETURNING *
    `;
    const result = await client.query(sql, userParams);
    updatedUser = result.rows[0];
  }

  if (data.career_start_date !== undefined || data.consultation_fee !== undefined) {
    const docSql = `
      INSERT INTO doctor_profiles (doctor_id, career_start_date, consultation_fee)
      VALUES ($1, COALESCE($2, CURRENT_DATE), COALESCE($3, 0))
      ON CONFLICT (doctor_id) DO UPDATE SET
        career_start_date = COALESCE($2, doctor_profiles.career_start_date),
        consultation_fee = COALESCE($3, doctor_profiles.consultation_fee),
        updated_at = NOW()
    `;
    await client.query(docSql, [
      userId,
      data.career_start_date !== undefined ? data.career_start_date : null,
      data.consultation_fee !== undefined ? data.consultation_fee : null
    ]);
  }

  if (!updatedUser) {
    const res = await client.query('SELECT * FROM users WHERE id = $1', [userId]);
    updatedUser = res.rows[0];
  }

  return updatedUser;
};

const getUserFullProfile = async (client, userId) => {
  const userSql = `
    SELECT id, full_name, email, phone, role, is_active, created_at, profile_photo, date_of_birth,
           EXTRACT(YEAR FROM AGE(date_of_birth)) AS age
    FROM users
    WHERE id = $1 AND is_deleted = FALSE
  `;
  
  const historySql = `
    SELECT height_cm, weight_kg, blood_type, chronic_diseases, allergies, current_medications, 
           emergency_contact_name, emergency_contact_phone, emergency_contact_relation,
           gender, occupation, marital_status
    FROM patient_profiles
    WHERE patient_id = $1
  `;
  
  const recordsSql = `
    SELECT mr.id, mr.record_type, mr.created_at, mr.diagnosis, mr.notes,
           u.full_name AS doctor_name
    FROM v_medical_records_decrypted mr
    INNER JOIN medical_records base ON base.id = mr.id
    INNER JOIN users u ON u.id = base.doctor_id
    WHERE mr.patient_id = $1 AND base.is_deleted = FALSE
    ORDER BY mr.created_at DESC
  `;

  const apptSql = `
    SELECT a.id, a.appointment_time, a.status, a.notes, a.duration_minutes,
           u.full_name AS doctor_name
    FROM appointments a
    INNER JOIN users u ON u.id = a.doctor_id
    WHERE a.patient_id = $1
    ORDER BY a.appointment_time DESC
  `;

  const aiSql = `
    SELECT id, created_at, analysis_type, summary, details, recommendations, risk_level, doctor_notes
    FROM ai_medical_analysis
    WHERE patient_id = $1 AND (is_deleted = FALSE OR is_deleted IS NULL)
    ORDER BY created_at DESC
  `;

  const [userRes, historyRes, recordsRes, apptRes, aiRes] = await Promise.all([
    client.query(userSql, [userId]),
    client.query(historySql, [userId]),
    client.query(recordsSql, [userId]),
    client.query(apptSql, [userId]),
    client.query(aiSql, [userId])
  ]);

  if (!userRes.rows[0]) return null;

  return {
    personal: userRes.rows[0],
    history: historyRes.rows[0] || null,
    medical_records: recordsRes.rows,
    appointments: apptRes.rows,
    ai_reports: aiRes.rows
  };
};

module.exports = {
  getSystemStats,
  getAllUsers,
  getAllAppointments,
  toggleUserActive,
  getRecentActivity,
  getSettings,
  updateSetting,
  updateAppointmentStatus,
  rescheduleAppointment,
  deleteAppointment,
  deleteUser,
  restoreUser,
  updateUser,
  getUserFullProfile,
};