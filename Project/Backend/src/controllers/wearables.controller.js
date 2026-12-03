const { runWithRLS }     = require('../config/db');
const queries            = require('../queries/wearables.queries');
const { success, error } = require('../utils/apiResponse');
const asyncHandler       = require('../middleware/asyncHandler');

// ─── Register Wearable Device ────────────────────────────────
const registerDevice = asyncHandler(async (req, res) => {
  const { id: patientId, role } = req.user;
  const { device_name, device_type } = req.body;

  if (!device_name) {
    return error(res, 'Device name is required', 400);
  }

  const device = await runWithRLS(patientId, role, async (client) => {
    return queries.registerDevice(client, patientId, device_name, device_type);
  });

  return success(res, device, 'Device registered successfully', 201);
});

// ─── Get Registered Devices ──────────────────────────────────
const getMyDevices = asyncHandler(async (req, res) => {
  const { id: patientId, role } = req.user;

  const devices = await runWithRLS(patientId, role, async (client) => {
    return queries.getPatientDevices(client, patientId);
  });

  return success(res, devices);
});

// ─── Sync Vital Readings (with noise filtering) ──────────────
const syncVitals = asyncHandler(async (req, res) => {
  const { id: patientId, role } = req.user;
  const {
    session_id,
    temperature,
    steps,
    heart_rate,
    spo2,
    sleep_score,
    timestamp,
    device_id,
  } = req.body;

  if (!session_id) {
    return error(res, 'session_id is required', 400);
  }

  // 🚨 Physiologically Robust Validation (Filters out Room Temperature / Not-Worn status)
  const hr = heart_rate ? parseInt(heart_rate) : null;
  const temp = temperature ? parseFloat(temperature) : null;
  const o2 = spo2 ? parseInt(spo2) : null;

  // If heart rate, spo2 or temperature readings are outside active physiological ranges, reject them
  const isNotWorn = (temp && (temp < 32.0 || temp > 43.0)) || (hr && (hr < 30 || hr > 220)) || (o2 && (o2 < 50 || o2 > 100));

  if (isNotWorn) {
    if (device_id) {
      await runWithRLS(patientId, role, async (client) => {
        return queries.logDeviceSync(client, device_id, 'failed', 'Non-physiological readings detected (device likely not worn).');
      });
    }
    return error(res, 'Sync ignored: Non-physiological readings detected (device is likely not worn). Please ensure the smart band is securely strapped to your wrist.', 422);
  }

  const vital = await runWithRLS(patientId, role, async (client) => {
    if (device_id) {
      await queries.logDeviceSync(client, device_id, 'success');
    }

    return queries.insertVitalReading(client, {
      patient_id: patientId,
      session_id,
      temperature: temp,
      steps: steps ? parseInt(steps) : null,
      heart_rate: hr,
      spo2: o2,
      sleep_score: sleep_score ? parseInt(sleep_score) : null,
      timestamp: timestamp || new Date(),
    });
  });

  return success(res, vital, 'Vitals synchronized successfully', 201);
});

// ─── Get Patient Vitals (For Patients & Doctors under RLS) ───
const getPatientVitals = asyncHandler(async (req, res) => {
  const { id: currentUserId, role } = req.user;
  const { patientId } = req.params;
  const { limit = 50, offset = 0 } = req.query;

  // If the requester is a patient, they can only view their own vitals
  const targetPatientId = role === 'patient' ? currentUserId : patientId;

  if (!targetPatientId) {
    return error(res, 'Patient ID is required', 400);
  }

  const vitals = await runWithRLS(currentUserId, role, async (client) => {
    return queries.getPatientVitals(client, targetPatientId, parseInt(limit), parseInt(offset));
  });

  return success(res, vitals);
});

// ─── Create/Save Wearable Analysis ───────────────────────────
const createWearableAnalysis = asyncHandler(async (req, res) => {
  const { id: currentUserId, role } = req.user;
  const { patient_id, session_id, analysis } = req.body;

  if (role !== 'patient' && role !== 'doctor') {
    return error(res, 'Not authorized to create wearable analysis', 403);
  }

  const targetPatientId = role === 'patient' ? currentUserId : patient_id;

  if (!targetPatientId || !session_id || !analysis) {
    return error(res, 'patient_id, session_id, and analysis are required', 400);
  }

  const runRole = role === 'doctor' ? 'admin' : role;

  const result = await runWithRLS(currentUserId, runRole, async (client) => {
    return queries.insertWearableAnalysis(client, targetPatientId, session_id, analysis);
  });

  return success(res, result, 'Wearable analysis saved successfully', 201);
});

// ─── Get Patient Wearable Analyses ───────────────────────────
const getPatientWearableAnalyses = asyncHandler(async (req, res) => {
  const { id: currentUserId, role } = req.user;
  const { patientId } = req.params;
  const { limit = 50, offset = 0 } = req.query;

  const targetPatientId = role === 'patient' ? currentUserId : patientId;

  if (!targetPatientId) {
    return error(res, 'Patient ID is required', 400);
  }

  const runRole = role === 'doctor' ? 'admin' : role;

  const analyses = await runWithRLS(currentUserId, runRole, async (client) => {
    return queries.getPatientWearableAnalyses(client, targetPatientId, parseInt(limit), parseInt(offset));
  });

  return success(res, analyses);
});

// ─── Delete Wearable Analysis ───────────────────────────
const deleteWearableAnalysis = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { id: analysisId } = req.params;

  if (role !== 'patient' && role !== 'doctor') {
    return error(res, 'Not authorized to delete wearable analysis', 403);
  }

  const runRole = role === 'doctor' ? 'admin' : role;

  const deleted = await runWithRLS(userId, runRole, async (client) => {
    return queries.deleteWearableAnalysis(client, analysisId, role === 'patient' ? userId : null);
  });

  if (!deleted) {
    return error(res, 'Wearable analysis not found or not authorized to delete', 404);
  }

  return success(res, deleted, 'Wearable analysis deleted successfully');
});

module.exports = {
  registerDevice,
  getMyDevices,
  syncVitals,
  getPatientVitals,
  createWearableAnalysis,
  getPatientWearableAnalyses,
  deleteWearableAnalysis,
};
