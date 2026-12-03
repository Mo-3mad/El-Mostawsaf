const getDoctorPendingAnalysis = async (client) => {
  // RLS filters this view automatically based on current_user_id
  const sql = `
    SELECT id, patient_id, patient_name, analysis_type, 
           summary, recommendations, risk_level, confidence_score, 
           status, created_at
    FROM v_doctor_pending_analysis
  `;
  const result = await client.query(sql);
  return result.rows;
};

const getPatientAIAnalysis = async (client) => {
  // RLS filters this view automatically based on current_user_id
  const sql = `
    SELECT id, patient_id, analysis_type, summary, details, 
           recommendations, risk_level, confidence_score, status, 
           model_name, created_at
    FROM v_patient_ai_analysis
    ORDER BY created_at DESC
  `;
  const result = await client.query(sql);
  return result.rows;
};

const reviewAnalysis = async (client, analysisId, doctorId, status, doctorNotes) => {
  const sql = `
    UPDATE ai_medical_analysis
    SET status = $1,
        reviewed_by = $2,
        reviewed_at = NOW(),
        doctor_notes = $3,
        updated_at = NOW()
    WHERE id = $4 AND doctor_id = $2 AND is_deleted = FALSE
    RETURNING id, status, reviewed_at, doctor_notes
  `;
  const result = await client.query(sql, [status, doctorId, doctorNotes || null, analysisId]);
  return result.rows[0] || null;
};

const insertAIAnalysis = async (client, patientId, data) => {
  const {
    analysis_type = 'symptom_analysis',
    summary,
    details = {},
    recommendations = {},
    risk_level = 'low',
    confidence_score = 0.9,
    model_name = 'Gemini 1.5 Flash',
    model_version = '1.5.0',
    tokens_used = 0,
    status = 'pending',
    chat_session_id = null,
    doctor_id = null,
    record_id = null,
    vital_reading_id = null
  } = data;

  const sql = `
    INSERT INTO ai_medical_analysis (
      patient_id, doctor_id, record_id, vital_reading_id, chat_session_id,
      analysis_type, summary, details, recommendations, risk_level,
      confidence_score, model_name, model_version, tokens_used, status
    )
    VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15)
    RETURNING id, patient_id, doctor_id, record_id, vital_reading_id, chat_session_id,
              analysis_type, summary, details, recommendations, risk_level,
              confidence_score, model_name, model_version, tokens_used, status, created_at
  `;

  const result = await client.query(sql, [
    patientId,
    doctor_id,
    record_id,
    vital_reading_id,
    chat_session_id,
    analysis_type,
    summary,
    typeof details === 'string'
      ? ((details.trim().startsWith('{') || details.trim().startsWith('[')) ? details : JSON.stringify(details))
      : JSON.stringify(details),
    typeof recommendations === 'string'
      ? ((recommendations.trim().startsWith('{') || recommendations.trim().startsWith('[')) ? recommendations : JSON.stringify(recommendations))
      : JSON.stringify(recommendations),
    risk_level,
    confidence_score,
    model_name,
    model_version,
    tokens_used,
    status
  ]);

  return result.rows[0];
};

const deletePatientAnalysis = async (client, analysisId, patientId) => {
  const sql = `
    UPDATE ai_medical_analysis
    SET is_deleted = TRUE,
        updated_at = NOW()
    WHERE id = $1 AND ($2::uuid IS NULL OR patient_id = $2) AND is_deleted = FALSE
    RETURNING id
  `;
  const result = await client.query(sql, [analysisId, patientId]);
  return result.rows[0] || null;
};

module.exports = {
  getDoctorPendingAnalysis,
  getPatientAIAnalysis,
  reviewAnalysis,
  insertAIAnalysis,
  deletePatientAnalysis,
};
