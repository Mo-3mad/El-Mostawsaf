const registerDevice = async (client, patientId, deviceName, deviceType) => {
  const sql = `
    INSERT INTO wearable_devices (patient_id, device_name, device_type)
    VALUES ($1, $2, $3)
    ON CONFLICT DO NOTHING
    RETURNING id, patient_id, device_name, device_type, registered_at
  `;
  const result = await client.query(sql, [patientId, deviceName, deviceType || 'Smart Band']);
  return result.rows[0];
};

const getPatientDevices = async (client, patientId) => {
  const sql = `
    SELECT id, device_name, device_type, registered_at
    FROM wearable_devices
    WHERE patient_id = $1
    ORDER BY registered_at DESC
  `;
  const result = await client.query(sql, [patientId]);
  return result.rows;
};

const insertVitalReading = async (client, data) => {
  const {
    patient_id,
    session_id,
    temperature,
    steps,
    heart_rate,
    spo2,
    sleep_score,
    timestamp
  } = data;

  const sql = `
    INSERT INTO wearable_readings (
      patient_id, session_id, temperature, steps, 
      heart_rate, spo2, sleep_score, timestamp
    )
    VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
    RETURNING id, patient_id, session_id, temperature, steps, 
              heart_rate, spo2, sleep_score, timestamp, created_at
  `;

  const result = await client.query(sql, [
    patient_id,
    session_id,
    temperature || null,
    steps || null,
    heart_rate || null,
    spo2 || null,
    sleep_score || null,
    timestamp || new Date()
  ]);

  return result.rows[0];
};

const getPatientVitals = async (client, patientId, limit = 50, offset = 0) => {
  const sql = `
    SELECT id, session_id, temperature, steps, 
           heart_rate, spo2, sleep_score, timestamp, created_at
    FROM wearable_readings
    WHERE patient_id = $1
    ORDER BY timestamp DESC
    LIMIT $2 OFFSET $3
  `;
  const result = await client.query(sql, [patientId, limit, offset]);
  return result.rows;
};

const logDeviceSync = async (client, deviceId, status, errorMessage = null) => {
  const sql = `
    INSERT INTO device_sync_logs (device_id, status, error_message)
    VALUES ($1, $2, $3)
    RETURNING id, sync_time, status
  `;
  const result = await client.query(sql, [deviceId, status, errorMessage]);
  return result.rows[0];
};

const insertWearableAnalysis = async (client, patientId, sessionId, analysis) => {
  const sql = `
    INSERT INTO wearable_analyses (patient_id, session_id, analysis)
    VALUES ($1, $2, $3)
    RETURNING id, patient_id, session_id, analysis, created_at
  `;
  const result = await client.query(sql, [patientId, sessionId, analysis]);
  return result.rows[0];
};

const getPatientWearableAnalyses = async (client, patientId, limit = 50, offset = 0) => {
  const sql = `
    SELECT id, session_id, analysis, created_at
    FROM wearable_analyses
    WHERE patient_id = $1
    ORDER BY created_at DESC
    LIMIT $2 OFFSET $3
  `;
  const result = await client.query(sql, [patientId, limit, offset]);
  return result.rows;
};

const deleteWearableAnalysis = async (client, analysisId, patientId) => {
  const sql = `
    DELETE FROM wearable_analyses
    WHERE id = $1 AND ($2::uuid IS NULL OR patient_id = $2)
    RETURNING id
  `;
  const result = await client.query(sql, [analysisId, patientId]);
  return result.rows[0] || null;
};

module.exports = {
  registerDevice,
  getPatientDevices,
  insertVitalReading,
  getPatientVitals,
  logDeviceSync,
  insertWearableAnalysis,
  getPatientWearableAnalyses,
  deleteWearableAnalysis,
};
