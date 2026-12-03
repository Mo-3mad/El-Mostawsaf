const { decrypt } = require('../utils/encryption');

const getPatients = async (client, doctorId, search = '') => {
  const sql = `
    SELECT DISTINCT
      u.id, u.full_name, u.phone, u.email, u.created_at,
      MAX(a.appointment_time) AS last_visit,
      COUNT(a.id)             AS total_visits
    FROM users u
    LEFT JOIN appointments a
      ON a.patient_id = u.id AND a.doctor_id = $1
    WHERE u.role       = 'patient'
      AND u.is_deleted = FALSE
      AND ($2 = '' OR u.full_name ILIKE '%' || $2 || '%'
                   OR u.phone     ILIKE '%' || $2 || '%')
    GROUP BY u.id
    ORDER BY last_visit DESC NULLS LAST, u.full_name ASC
    LIMIT 50
  `;
  const result = await client.query(sql, [doctorId, search]);
  return result.rows;
};

const getPatientDetails = async (client, patientId, doctorId) => {
  const userSql = `
    SELECT id, full_name, phone, email, date_of_birth, profile_photo, created_at
    FROM users
    WHERE id = $1 AND role = 'patient' AND is_deleted = FALSE
  `;

  const apptSql = `
    SELECT id, appointment_time, status, notes, duration_minutes
    FROM appointments
    WHERE patient_id = $1 AND doctor_id = $2
    ORDER BY appointment_time DESC LIMIT 5
  `;

  const [userResult, apptResult] = await Promise.all([
    client.query(userSql, [patientId]),
    client.query(apptSql, [patientId, doctorId]),
  ]);

  if (!userResult.rows[0]) return null;

  return {
    ...userResult.rows[0],
    recent_appointments: apptResult.rows,
  };
};

const getPatientSummary = async (client, patientId) => {
  const patientSql = `
    SELECT id, full_name, phone, email,
      EXTRACT(YEAR FROM AGE(date_of_birth)) AS age
    FROM users
    WHERE id = $1 AND role = 'patient' AND is_deleted = FALSE
  `;

  const apptSql = `
    SELECT a.appointment_time, a.status, a.notes,
      u.full_name AS doctor_name, s.name AS specialization
    FROM appointments a
    INNER JOIN users u ON u.id = a.doctor_id
    LEFT JOIN specializations s ON s.id = u.specialization_id
    WHERE a.patient_id = $1
    ORDER BY a.appointment_time DESC LIMIT 5
  `;

  const recordsSql = `
    SELECT mr.id, mr.record_type, mr.created_at,
      mr.diagnosis, mr.notes,
      u.full_name AS doctor_name
    FROM v_medical_records_decrypted mr
    INNER JOIN medical_records base ON base.id = mr.id
    INNER JOIN users u ON u.id = base.doctor_id
    WHERE mr.patient_id = $1 AND base.is_deleted = FALSE
    ORDER BY mr.created_at DESC LIMIT 5
  `;

  const [patient, appointments, records] = await Promise.all([
    client.query(patientSql, [patientId]),
    client.query(apptSql, [patientId]),
    client.query(recordsSql, [patientId]),
  ]);

  if (!patient.rows[0]) return null;

  return {
    patient: patient.rows[0],
    last_appointments: appointments.rows,
    medical_records: records.rows,
  };
};

const getPatientHistory = async (client, patientId) => {
  const sql = `
    SELECT 
      p.patient_id AS user_id,
      p.height_cm AS height,
      p.weight_kg AS weight,
      p.blood_type,
      p.gender,
      p.occupation,
      p.marital_status,
      p.chronic_diseases,
      p.allergies,
      p.current_medications,
      p.emergency_contact_name,
      p.emergency_contact_phone,
      p.emergency_contact_relation,
      p.insurance_provider,
      p.insurance_number,
      p.notes,
      EXTRACT(YEAR FROM AGE(u.date_of_birth)) AS age
    FROM patient_profiles p
    LEFT JOIN users u ON p.patient_id = u.id
    WHERE p.patient_id = $1
  `;
  const result = await client.query(sql, [patientId]);
  return result.rows[0] || null;
};

const savePatientHistory = async (client, patientId, data) => {
  const {
    date_of_birth,
    height,
    weight,
    blood_type,
    gender,
    occupation,
    marital_status,
    chronic_diseases,
    allergies,
    current_medications,
    emergency_contact_name,
    emergency_contact_phone,
    emergency_contact_relation,
    insurance_provider,
    insurance_number,
    notes
  } = data;

  if (date_of_birth) {
    await client.query('UPDATE users SET date_of_birth = $1, updated_at = NOW() WHERE id = $2', [date_of_birth, patientId]);
  }

  const sql = `
    INSERT INTO patient_profiles 
      (
        patient_id, height_cm, weight_kg, blood_type, gender,
        occupation, marital_status, chronic_diseases, allergies, current_medications,
        emergency_contact_name, emergency_contact_phone, emergency_contact_relation,
        insurance_provider, insurance_number, notes
      )
    VALUES 
      (
        $1, $2, $3, $4, $5,
        $6, $7, $8::TEXT[], $9::TEXT[], $10::TEXT[],
        $11, $12, $13,
        $14, $15, $16
      )
    ON CONFLICT (patient_id) 
    DO UPDATE SET
      height_cm                   = EXCLUDED.height_cm,
      weight_kg                   = EXCLUDED.weight_kg,
      blood_type                  = EXCLUDED.blood_type,
      gender                      = EXCLUDED.gender,
      occupation                  = EXCLUDED.occupation,
      marital_status              = EXCLUDED.marital_status,
      chronic_diseases            = EXCLUDED.chronic_diseases,
      allergies                   = EXCLUDED.allergies,
      current_medications         = EXCLUDED.current_medications,
      emergency_contact_name       = EXCLUDED.emergency_contact_name,
      emergency_contact_phone      = EXCLUDED.emergency_contact_phone,
      emergency_contact_relation   = EXCLUDED.emergency_contact_relation,
      insurance_provider           = EXCLUDED.insurance_provider,
      insurance_number             = EXCLUDED.insurance_number,
      notes                        = EXCLUDED.notes,
      updated_at                  = NOW()
  `;

  await client.query(sql, [
    patientId,
    height || null,
    weight || null,
    blood_type || null,
    gender || null,
    occupation || null,
    marital_status || null,
    Array.isArray(chronic_diseases) ? chronic_diseases : null,
    Array.isArray(allergies) ? allergies : null,
    Array.isArray(current_medications) ? current_medications : null,
    emergency_contact_name || null,
    emergency_contact_phone || null,
    emergency_contact_relation || null,
    insurance_provider || null,
    insurance_number || null,
    notes || null
  ]);

  return getPatientHistory(client, patientId);
};

module.exports = {
  getPatients,
  getPatientDetails,
  getPatientSummary,
  getPatientHistory,
  savePatientHistory
};