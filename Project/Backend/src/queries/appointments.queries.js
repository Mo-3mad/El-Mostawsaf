/**
 * ═══════════════════════════════════════════════════════
 * Appointments Queries
 * ═══════════════════════════════════════════════════════
 */

// ─── 1. Get All Appointments (with filters) ───────────────────────
const getAppointments = async (client, userId, filters = {}) => {
  // Auto-ignore scheduled/confirmed appointments older than 30 minutes
  await client.query(`
    UPDATE appointments
    SET    status = 'ignored'
    WHERE  status IN ('scheduled', 'confirmed')
      AND  appointment_time + interval '30 minutes' <= NOW()
  `);

  const { status, date, search = '', limit = 20, offset = 0, role } = filters;

  // Filter based on Role: Patient views their appointments, Doctor views theirs
  const userColumn = role === 'patient' ? 'a.patient_id' : 'a.doctor_id';

  let conditions = [`${userColumn} = $1`];
  let params     = [userId];
  let paramIndex = 2;

  if (status) {
    conditions.push(`a.status = $${paramIndex}`);
    params.push(status);
    paramIndex++;
  }

  if (date) {
    conditions.push(`a.appointment_time::date = $${paramIndex}`);
    params.push(date);
    paramIndex++;
  }

  if (search) {
    conditions.push(`(u.full_name ILIKE $${paramIndex} OR u.phone ILIKE $${paramIndex} OR ud.full_name ILIKE $${paramIndex})`);
    params.push(`%${search}%`);
    paramIndex++;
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
      u.id        AS patient_id,
      u.full_name AS patient_name,
      u.phone     AS patient_phone,
      u.profile_photo AS patient_photo,
      a.doctor_id,
      ud.profile_photo AS doctor_photo,
      ud.full_name AS doctor_name,
      s.name       AS specialty,
      dp.profile_image_url AS doctor_image_url,
      dp.consultation_fee
    FROM appointments a
    INNER JOIN users u ON u.id = a.patient_id
    INNER JOIN users ud ON ud.id = a.doctor_id
    LEFT JOIN specializations s ON s.id = ud.specialization_id
    LEFT JOIN doctor_profiles dp ON dp.doctor_id = a.doctor_id
    WHERE ${conditions.join(' AND ')}
    ORDER BY ABS(EXTRACT(EPOCH FROM (a.appointment_time - NOW()))) ASC
    LIMIT $${paramIndex} OFFSET $${paramIndex + 1}
  `;

  const result = await client.query(sql, params);
  return result.rows;
};

// ─── 2. Get Single Appointment ────────────────────────────────────
const getAppointmentById = async (client, appointmentId, userId, role) => {
  // Auto-ignore scheduled/confirmed appointments older than 30 minutes
  await client.query(`
    UPDATE appointments
    SET    status = 'ignored'
    WHERE  status IN ('scheduled', 'confirmed')
      AND  appointment_time + interval '30 minutes' <= NOW()
  `);

  const userColumn = role === 'patient' ? 'a.patient_id' : 'a.doctor_id';

  const sql = `
    SELECT
      a.id,
      a.appointment_time,
      a.duration_minutes,
      a.status,
      a.notes,
      a.created_at,
      u.id        AS patient_id,
      u.full_name AS patient_name,
      u.phone     AS patient_phone,
      u.email     AS patient_email,
      u.profile_photo AS patient_photo,
      a.doctor_id,
      ud.profile_photo AS doctor_photo,
      ud.full_name AS doctor_name,
      s.name       AS specialty,
      dp.profile_image_url AS doctor_image_url,
      dp.consultation_fee
    FROM appointments a
    INNER JOIN users u ON u.id = a.patient_id
    INNER JOIN users ud ON ud.id = a.doctor_id
    LEFT JOIN specializations s ON s.id = ud.specialization_id
    LEFT JOIN doctor_profiles dp ON dp.doctor_id = a.doctor_id
    WHERE a.id        = $1
      AND ${userColumn} = $2
  `;

  const result = await client.query(sql, [appointmentId, userId]);
  return result.rows[0] || null;
};

// ─── 3. Create Appointment ────────────────────────────────────────
const createAppointment = async (client, data) => {
  const { patient_id, doctor_id, appointment_time, duration_minutes = 30, notes, appointment_type = 'disclosure' } = data;

  const sql = `
    INSERT INTO appointments
      (patient_id, doctor_id, appointment_time, duration_minutes, notes, status, appointment_type)
    VALUES
      ($1, $2, $3, $4, $5, 'scheduled', $6)
    RETURNING *
  `;

  const result = await client.query(sql, [
    patient_id,
    doctor_id,
    appointment_time,
    duration_minutes,
    notes || null,
    appointment_type
  ]);

  return result.rows[0];
};

// ─── 4. Update Appointment Status ─────────────────────────────────
const updateAppointmentStatus = async (client, appointmentId, userId, role, status) => {
  const userColumn = role === 'patient' ? 'patient_id' : 'doctor_id';

  const sql = `
    UPDATE appointments
    SET    status = $1
    WHERE  id        = $2
      AND  ${userColumn} = $3
    RETURNING *
  `;

  const result = await client.query(sql, [status, appointmentId, userId]);
  return result.rows[0] || null;
};

// ─── 5. Update Appointment Details ────────────────────────────────
const updateAppointment = async (client, appointmentId, userId, role, data) => {
  const { appointment_time, duration_minutes, notes, status } = data;
  const userColumn = role === 'patient' ? 'patient_id' : 'doctor_id';

  const sql = `
    UPDATE appointments
    SET
      appointment_time = COALESCE($1, appointment_time),
      duration_minutes = COALESCE($2, duration_minutes),
      notes            = COALESCE($3, notes),
      status           = COALESCE($4, status)
    WHERE id        = $5
      AND ${userColumn} = $6
    RETURNING *
  `;

  const result = await client.query(sql, [
    appointment_time || null,
    duration_minutes || null,
    notes            || null,
    status           || null,
    appointmentId,
    userId,
  ]);

  return result.rows[0] || null;
};

// ─── 6. Cancel Appointment ────────────────────────────────────────
const cancelAppointment = async (client, appointmentId, userId, role) => {
  const userColumn = role === 'patient' ? 'patient_id' : 'doctor_id';

  const sql = `
    UPDATE appointments
    SET    status = 'cancelled'
    WHERE  id        = $1
      AND  ${userColumn} = $2
      AND  status    = 'scheduled'
    RETURNING *
  `;

  const result = await client.query(sql, [appointmentId, userId]);
  return result.rows[0] || null;
};

// ─── 7. Check Patient Exists ──────────────────────────────────────
const getPatientById = async (client, patientId) => {
  const sql = `
    SELECT id, full_name, email, phone
    FROM   users
    WHERE  id         = $1
      AND  role       = 'patient'
      AND  is_deleted = FALSE
  `;

  const result = await client.query(sql, [patientId]);
  return result.rows[0] || null;
};

// ─── 8. Check Doctor Availability ────────────────────────────────
const checkSlotAvailable = async (client, doctorId, appointmentTime, durationMinutes = 30, excludeId = null) => {
  const sql = `
    SELECT id FROM appointments
    WHERE  doctor_id = $1
      AND  status   != 'cancelled'
      AND  id        != COALESCE($4, -1)
      AND  tsrange(
             appointment_time,
             appointment_time + (duration_minutes || ' minutes')::interval
           )
           &&
           tsrange(
             $2::timestamp,
             $2::timestamp + ($3 || ' minutes')::interval
           )
  `;

  const result = await client.query(sql, [
    doctorId,
    appointmentTime,
    durationMinutes,
    excludeId,
  ]);

  return result.rows.length === 0; // true = available
};

module.exports = {
  getAppointments,
  getAppointmentById,
  createAppointment,
  updateAppointment,
  updateAppointmentStatus,
  cancelAppointment,
  getPatientById,
  checkSlotAvailable,
};
// Add this function at the end
const createAppointmentWithNotification = async (client, data, notifQueries) => {
  const appointment = await createAppointment(client, data);

  const getLocalStr = (isoStr) => {
    try {
      if (!isoStr) return '';
      const d = new Date(isoStr);
      return d.toLocaleString('en-US', {
        timeZone: 'Africa/Cairo',
        month: 'short', day: 'numeric',
        hour: '2-digit', minute: '2-digit', hour12: true
      });
    } catch (e) {
      return new Date(isoStr).toLocaleString('en-US', {
        timeZone: 'Africa/Cairo',
        month: 'short', day: 'numeric',
        hour: '2-digit', minute: '2-digit', hour12: true
      });
    }
  };

  const formattedTime = getLocalStr(data.appointment_time);

  // Notification for the doctor
  await notifQueries.createNotification(
    client,
    data.doctor_id,
    `New appointment booked by patient on ${formattedTime}`
  );

  // Notification for the patient
  await notifQueries.createNotification(
    client,
    data.patient_id,
    `Your appointment has been confirmed for ${formattedTime}`
  );

  return appointment;
};

module.exports = {
  getAppointments,
  getAppointmentById,
  createAppointment,
  createAppointmentWithNotification, // ✅ New
  updateAppointment,
  updateAppointmentStatus,
  cancelAppointment,
  getPatientById,
  checkSlotAvailable,
};