// ─── 1. Get Doctors List ────────────────────────────────────────
const getDoctors = async (client, filters = {}) => {
  const { specialization_id, search = '', limit = 20, offset = 0 } = filters;

  let conditions = [`u.role = 'doctor'`, `u.is_deleted = FALSE`, `u.is_active = TRUE`];
  let params = [];
  let idx = 1;

  if (specialization_id) {
    conditions.push(`u.specialization_id = $${idx}`);
    params.push(specialization_id);
    idx++;
  }

  if (search) {
    conditions.push(`u.full_name ILIKE $${idx}`);
    params.push(`%${search}%`);
    idx++;
  }
  
  params.push(limit, offset);

  const sql = `
    SELECT
      u.id,
      u.full_name,
      u.phone,
      u.profile_photo,
      s.name AS specialization,
      s.id   AS specialization_id,
      dp.profile_image_url,
      dp.consultation_fee,
      dp.average_rating,
      dp.total_reviews,
      dp.career_start_date,
      EXTRACT(YEAR FROM AGE(CURRENT_DATE, dp.career_start_date)) AS years_of_experience,
      // Number of completed appointments
      COUNT(a.id) FILTER (WHERE a.status = 'completed') AS total_completed,
      // Today's appointments
      COUNT(a.id) FILTER (
        WHERE a.status = 'scheduled'
        AND a.appointment_time::date = CURRENT_DATE
      ) AS todays_count
    FROM users u
    LEFT JOIN specializations s ON s.id = u.specialization_id
    LEFT JOIN doctor_profiles dp ON dp.doctor_id = u.id
    LEFT JOIN appointments a    ON a.doctor_id = u.id
    WHERE ${conditions.join(' AND ')}
    GROUP BY u.id, s.name, s.id, dp.profile_image_url, dp.consultation_fee, dp.average_rating, dp.total_reviews, u.profile_photo, dp.career_start_date
    ORDER BY u.full_name ASC
    LIMIT $${idx} OFFSET $${idx + 1}
  `;

  const result = await client.query(sql, params);
  return result.rows;
};

// ─── 2. Single Doctor Details ──────────────────────────────────
const getDoctorById = async (client, doctorId) => {
  const sql = `
    SELECT
      u.id,
      u.full_name,
      u.phone,
      u.email,
      u.profile_photo,
      s.name AS specialization,
      s.id   AS specialization_id,
      dp.bio,
      dp.profile_image_url,
      dp.consultation_fee,
      dp.career_start_date,
      EXTRACT(YEAR FROM AGE(CURRENT_DATE, dp.career_start_date)) AS years_of_experience,
      dp.clinic_location,
      dp.clinic_address,
      dp.clinic_phone,
      dp.languages,
      dp.average_rating,
      dp.total_reviews,
      dp.total_appointments,
      -- availability
      (
        SELECT json_agg(
          json_build_object(
            'day', da.day_of_week,
            'start', da.start_time,
            'end', da.end_time
          )
        )
        FROM doctor_availability da
        WHERE da.doctor_id = u.id
      ) AS available_days
    FROM users u
    LEFT JOIN doctor_profiles dp    ON dp.doctor_id = u.id
    LEFT JOIN specializations s     ON s.id = u.specialization_id
    WHERE u.id         = $1
      AND u.role       = 'doctor'
      AND u.is_deleted = FALSE
      AND u.is_active  = TRUE
  `;

  const result = await client.query(sql, [doctorId]);
  return result.rows[0] || null;
};

function parseLocalDateInCairo(dateStr, timeStr) {
  const utcStr = `${dateStr}T${timeStr}Z`;
  const date = new Date(utcStr);

  const formatter = new Intl.DateTimeFormat('en-US', {
    timeZone: 'Africa/Cairo',
    year: 'numeric', month: 'numeric', day: 'numeric',
    hour: 'numeric', minute: 'numeric', second: 'numeric',
    hour12: false
  });

  const parts = formatter.formatToParts(date);
  const partVal = (type) => parts.find(p => p.type === type).value;

  let hour = parseInt(partVal('hour'));
  if (hour === 24) hour = 0;

  const tzDate = new Date(Date.UTC(
    parseInt(partVal('year')),
    parseInt(partVal('month')) - 1,
    parseInt(partVal('day')),
    hour,
    parseInt(partVal('minute')),
    parseInt(partVal('second'))
  ));

  const offset = tzDate.getTime() - date.getTime();
  return new Date(date.getTime() - offset);
}

const getDoctorAvailableSlots = async (client, doctorId, date) => {
  const dayOfWeek = new Date(date).getDay();

  // Get availability from the table
  const availSql = `
    SELECT start_time, end_time
    FROM doctor_availability
    WHERE doctor_id = $1
      AND day_of_week = $2
  `;
  const availResult = await client.query(availSql, [doctorId, dayOfWeek]);
  if (!availResult.rows[0]) return [];

  const { start_time, end_time } = availResult.rows[0];

  // Get booked appointments from the table
  const bookedSql = `
    SELECT appointment_time AS booked_from,
           appointment_time + (duration_minutes || ' minutes')::interval AS booked_until
    FROM appointments
    WHERE doctor_id = $1
      AND appointment_time >= ($2::date - INTERVAL '1 day')
      AND appointment_time < ($2::date + INTERVAL '2 day')
      AND status IN ('scheduled', 'completed')
  `;
  const bookedResult = await client.query(bookedSql, [doctorId, date]);
  const booked = bookedResult.rows;

  // Make slots every 30 minutes
  const slots = [];
  const slotDuration = 30;
  const dateStr = date.split('T')[0];

  let current = parseLocalDateInCairo(dateStr, start_time);
  const end = parseLocalDateInCairo(dateStr, end_time);

  while (current < end) {
    const slotEnd = new Date(current.getTime() + slotDuration * 60000);
    if (slotEnd > end) break;

    const isInFuture = current > new Date();
    const isBooked = booked.some(b => {
      const bStart = new Date(b.booked_from);
      const bEnd = new Date(b.booked_until);
      return current < bEnd && slotEnd > bStart;
    });

    slots.push({
      time: current.toISOString(),
      time_label: current.toLocaleTimeString('en-US', {
        timeZone: 'Africa/Cairo',
        hour: '2-digit', minute: '2-digit', hour12: true
      }),
      available: isInFuture && !isBooked,
    });

    current = slotEnd;
  }

  return slots;
};

// ─── 4. Get All Specializations ─────────────────────────────────────
const getAllSpecializations = async (client) => {
  const result = await client.query(
    'SELECT id, name, description FROM specializations ORDER BY name'
  );
  return result.rows;
};

// ─── 5. Update Availability ─────────────────────────────────
const updateDoctorAvailability = async (client, doctorId, schedule) => {
  // schedule = [{ day_of_week, start_time, end_time }, ...]

  // 1. Delete existing schedule
  await client.query('DELETE FROM doctor_availability WHERE doctor_id = $1', [doctorId]);

  // 2. Insert new schedule
  if (!schedule || schedule.length === 0) return;

  const values = [];
  const params = [];
  let idx = 1;

  schedule.forEach((s) => {
    values.push(`($${idx++}, $${idx++}, $${idx++}, $${idx++})`);
    params.push(doctorId, s.day_of_week, s.start_time, s.end_time);
  });

  const sql = `
    INSERT INTO doctor_availability (doctor_id, day_of_week, start_time, end_time)
    VALUES ${values.join(', ')}
  `;

  await client.query(sql, params);
};

module.exports = {
  getDoctors,
  getDoctorById,
  getDoctorAvailableSlots,
  getAllSpecializations,
  updateDoctorAvailability,
};