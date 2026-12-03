const getRecords = async (client, userId, role, filters = {}) => {
  const { patient_id, record_type, limit = 20, offset = 0 } = filters;

  let conditions = ['base.is_deleted = FALSE'];
  let params     = [userId];
  let idx        = 2;

  if (role === 'doctor') {
    conditions.push('base.doctor_id = $1');
  } else if (role === 'patient') {
    conditions.push('mr.patient_id = $1');
  }

  if (patient_id && role !== 'patient') {
    conditions.push(`mr.patient_id = $${idx}`);
    params.push(patient_id);
    idx++;
  }

  if (record_type) {
    conditions.push(`mr.record_type = $${idx}`);
    params.push(record_type);
    idx++;
  }

  params.push(limit, offset);

  const sql = `
    SELECT
      mr.id, mr.record_type, mr.created_at, mr.updated_at,
      mr.diagnosis, mr.notes,
      u.id AS patient_id, u.full_name AS patient_name
    FROM v_medical_records_decrypted mr
    INNER JOIN medical_records base ON base.id = mr.id
    INNER JOIN users u ON u.id = mr.patient_id
    WHERE ${conditions.join(' AND ')}
    ORDER BY mr.created_at DESC
    LIMIT $${idx} OFFSET $${idx + 1}
  `;

  const result = await client.query(sql, params);
  return result.rows;
};

const getRecordById = async (client, recordId, doctorId) => {
  const sql = `
    SELECT
      mr.id, mr.record_type, mr.created_at, mr.updated_at,
      mr.diagnosis, mr.notes,
      u.id AS patient_id, u.full_name AS patient_name, u.phone AS patient_phone
    FROM v_medical_records_decrypted mr
    INNER JOIN medical_records base ON base.id = mr.id
    INNER JOIN users u ON u.id = mr.patient_id
    WHERE mr.id = $1 AND base.doctor_id = $2 AND base.is_deleted = FALSE
  `;

  const result = await client.query(sql, [recordId, doctorId]);
  return result.rows[0] || null;
};

const createRecord = async (client, data) => {
  const { patient_id, doctor_id, record_type, diagnosis, notes } = data;

  const sql = `
    INSERT INTO medical_records
      (patient_id, doctor_id, record_type, diagnosis, notes)
    VALUES ($1, $2, $3, $4, $5)
    RETURNING id, patient_id, doctor_id, record_type, created_at
  `;

  const result = await client.query(sql, [
    patient_id, doctor_id, record_type,
    diagnosis, notes,
  ]);

  return result.rows[0];
};

const updateRecord = async (client, recordId, doctorId, data) => {
  const { diagnosis, notes, record_type } = data;

  const sql = `
    UPDATE medical_records
    SET
      diagnosis   = COALESCE($1, diagnosis),
      notes       = COALESCE($2, notes),
      record_type = COALESCE($3, record_type)
    WHERE id = $4 AND is_deleted = FALSE
    RETURNING id, record_type, updated_at
  `;

  const result = await client.query(sql, [
    diagnosis || null,
    notes     || null,
    record_type || null,
    recordId,
  ]);

  return result.rows[0] || null;
};

const deleteRecord = async (client, recordId, userId, role) => {
  let condition = 'doctor_id = $2';
  if (role === 'patient') condition = 'patient_id = $2';

  const sql = `
    UPDATE medical_records SET is_deleted = TRUE
    WHERE id = $1 AND ${condition} AND is_deleted = FALSE
    RETURNING id
  `;
  const result = await client.query(sql, [recordId, userId]);
  return result.rows[0] || null;
};

const getRecordsStats = async (client, doctorId) => {
  const sql = `
    SELECT
      COUNT(*) FILTER (WHERE record_type = 'diagnosis')    AS total_diagnoses,
      COUNT(*) FILTER (WHERE record_type = 'prescription') AS total_prescriptions,
      COUNT(*) FILTER (WHERE record_type = 'test')         AS total_tests,
      COUNT(*)                                              AS total_records
    FROM medical_records
    WHERE doctor_id = $1 AND is_deleted = FALSE
  `;
  const result = await client.query(sql, [doctorId]);
  return result.rows[0];
};

module.exports = {
  getRecords, getRecordById, createRecord,
  updateRecord, deleteRecord, getRecordsStats,
};