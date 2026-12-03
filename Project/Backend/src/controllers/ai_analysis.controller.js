const { runWithRLS } = require('../config/db');
const queries = require('../queries/ai_analysis.queries');
const { success, error } = require('../utils/apiResponse');
const asyncHandler = require('../middleware/asyncHandler');

// ─── Get AI Analysis Reports (Context Aware) ─────────────────
const getReports = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { patient_id } = req.query;

  // If specific patient is requested, use patient's context for decryption
  if (patient_id === 'undefined' || patient_id === 'null' || !patient_id) {
    if (req.query.patient_id) {
      return success(res, [], "No patient ID provided");
    }
  }

  if (patient_id && patient_id !== 'undefined' && patient_id !== 'null') {
    const reports = await runWithRLS(patient_id, 'patient', async (pClient) => {
      // Reuse the existing query function which safely queries the view
      // and doesn't query columns the patient view might not have (like doctor_notes)
      return queries.getPatientAIAnalysis(pClient);
    });
    return success(res, reports, 'AI reports retrieved successfully');
  }

  // Otherwise fetch using the current user's context
  const reports = await runWithRLS(userId, role, async (client) => {
    if (role === 'doctor') {
      return queries.getDoctorPendingAnalysis(client);
    } else if (role === 'patient') {
      return queries.getPatientAIAnalysis(client);
    }
  });

  return success(res, reports, 'AI reports retrieved successfully');
});

// ─── Review AI Report (Doctors Only) ─────────────────────────
const reviewReport = asyncHandler(async (req, res) => {
  const { id: doctorId, role } = req.user;
  const { id: reportId } = req.params;
  const { status, doctor_notes } = req.body;

  if (role !== 'doctor') {
    return error(res, 'Only doctors are authorized to review AI reports', 403);
  }

  if (!status || !['reviewed', 'dismissed'].includes(status)) {
    return error(res, 'Valid review status is required (reviewed, dismissed)', 400);
  }

  const updated = await runWithRLS(doctorId, role, async (client) => {
    return queries.reviewAnalysis(client, reportId, doctorId, status, doctor_notes);
  });

  if (!updated) {
    return error(res, 'Report not found or not assigned to this doctor', 404);
  }

  return success(res, updated, 'Report reviewed successfully');
});

// ─── Create/Save AI Analysis Report (Patients Only) ───────────
const createReport = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;

  if (role !== 'patient') {
    return error(res, 'Only patients are authorized to save AI analysis reports', 403);
  }

  // 1. Sanitize analysis_type: maps types to satisfy DB CHECK constraint
  if (req.body.analysis_type === 'symptom_analysis') {
    req.body.analysis_type = 'symptom_check';
  } else if (req.body.analysis_type === 'wearable_analysis') {
    req.body.analysis_type = 'vital_signs_analysis';
  }

  const report = await runWithRLS(userId, 'chatbot', async (client) => {
    // 2. Validate/resolve chat_session_id to satisfy foreign key (fk_chat_session) & CHECK source constraints
    let chatSessionId = req.body.chat_session_id;
    const uuidRegex = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

    if (!chatSessionId || !uuidRegex.test(chatSessionId)) {
      const chatQueries = require('../queries/chat.queries');
      const sessions = await chatQueries.getUserChatSessions(client);

      if (sessions && sessions.length > 0) {
        // Fallback to patient's latest active chat session ID
        chatSessionId = sessions[0].session_id || sessions[0].id;
      } else {
        // Fallback to creating a new valid chat session context
        const newSession = await chatQueries.createChatSession(client, userId, 'EHR Analysis', 'Gemini 1.5 Flash');
        chatSessionId = newSession.id || newSession.session_id;
      }
      req.body.chat_session_id = chatSessionId;
    }

    return queries.insertAIAnalysis(client, userId, req.body);
  });

  return success(res, report, 'Report saved successfully', 201);
});

// ─── Delete AI Report (Patients Only) ─────────────────────────
const deleteReport = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { id: reportId } = req.params;

  if (role !== 'patient' && role !== 'doctor') {
    return error(res, 'Not authorized to delete AI reports', 403);
  }

  // Use 'admin' if doctor to bypass patient-only RLS restrictions on AI reports, since doctors have full access
  const runRole = role === 'doctor' ? 'admin' : 'chatbot';

  const deleted = await runWithRLS(userId, runRole, async (client) => {
    return queries.deletePatientAnalysis(client, reportId, role === 'patient' ? userId : null);
  });

  if (!deleted) {
    return error(res, 'Report not found or not authorized to delete', 404);
  }

  return success(res, deleted, 'Report deleted successfully');
});

module.exports = {
  getReports,
  reviewReport,
  createReport,
  deleteReport,
};
