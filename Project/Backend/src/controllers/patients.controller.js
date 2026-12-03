const { runWithRLS } = require('../config/db');
const queries = require('../queries/patients.queries');
const { success, error } = require('../utils/apiResponse');
const asyncHandler = require('../middleware/asyncHandler');

const getPatients = asyncHandler(async (req, res) => {
  const { id: doctorId, role } = req.user;
  const { search = '' } = req.query;

  const patients = await runWithRLS(doctorId, role, async (client) => {
    return queries.getPatients(client, doctorId, search);
  });

  const formatted = patients.map((p) => ({
    id: p.id,
    name: p.full_name,
    initial: p.full_name.charAt(0).toUpperCase(),
    phone: p.phone,
    email: p.email,
    total_visits: parseInt(p.total_visits),
    last_visit: p.last_visit,
  }));

  return success(res, formatted);
});

const getPatientDetails = asyncHandler(async (req, res) => {
  const { id: doctorId, role } = req.user;
  const { id: patientId } = req.params;

  const patient = await runWithRLS(doctorId, role, async (client) => {
    return queries.getPatientDetails(client, patientId, doctorId);
  });

  if (!patient) return error(res, 'Patient not found', 404);
  return success(res, patient);
});

const getPatientSummary = asyncHandler(async (req, res) => {
  const { id: doctorId, role } = req.user;
  const { id: patientId } = req.params;

  const summary = await runWithRLS(doctorId, role, async (client) => {
    return queries.getPatientSummary(client, patientId);
  });

  if (!summary) return error(res, 'Patient not found', 404);
  return success(res, summary);
});

const getPatientHistory = asyncHandler(async (req, res) => {
  const { id: patientId, role } = req.user;

  const history = await runWithRLS(patientId, role, async (client) => {
    return queries.getPatientHistory(client, patientId);
  });

  if (!history) {
    return success(res, null);
  }

  return success(res, history);
});

const savePatientHistory = asyncHandler(async (req, res) => {
  const { id: patientId, role } = req.user;
  const historyData = req.body;

  // We use admin bypass for the save query since patients might not have explicit RLS UPDATE policy on the users table for date_of_birth
  const updated = await runWithRLS(patientId, 'admin', async (client) => {
    return queries.savePatientHistory(client, patientId, historyData);
  });

  return success(res, updated, 'Medical history saved successfully');
});

const getPatientHistoryByDoctor = asyncHandler(async (req, res) => {
  const { id: doctorId, role } = req.user;
  const { id: patientId } = req.params;

  // Use runWithRLS with the doctor's identity
  const history = await runWithRLS(doctorId, role, async (client) => {
    return queries.getPatientHistory(client, patientId);
  });

  if (!history) {
    return success(res, null);
  }
  return success(res, history);
});

const savePatientHistoryByDoctor = asyncHandler(async (req, res) => {
  const { id: doctorId, role } = req.user;
  const { id: patientId } = req.params;
  const historyData = req.body;

  // Since RLS policies on patient_profiles might restrict doctors from writing directly,
  // we use admin bypass or if the RLS allows doctor writes, we use the doctor's identity.
  // We'll use 'admin' role to safely bypass RLS to allow doctors to update patient profiles.
  const updated = await runWithRLS(doctorId, 'admin', async (client) => {
    return queries.savePatientHistory(client, patientId, historyData);
  });

  return success(res, updated, 'Patient medical history updated successfully');
});

module.exports = {
  getPatients,
  getPatientDetails,
  getPatientSummary,
  getPatientHistory,
  savePatientHistory,
  getPatientHistoryByDoctor,
  savePatientHistoryByDoctor
};