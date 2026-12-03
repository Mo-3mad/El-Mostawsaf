const { runWithRLS } = require('../config/db');
const { success, error } = require('../utils/apiResponse');
const asyncHandler = require('../middleware/asyncHandler');
const fs = require('fs');
const path = require('path');


// ─── Get Files for Patient ────────────────────────────────────
const getFiles = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { patientId } = req.params;

  // Doctors can see the patient's files, Patients can see their own
  const targetPatientId = role === 'patient' ? userId : patientId;

  if (!targetPatientId) {
    return error(res, 'Patient ID is required', 400);
  }

  const files = await runWithRLS(userId, role, async (client) => {
    const result = await client.query(
      `SELECT id, patient_id, record_id, uploaded_by, title, file_url, file_type, uploaded_at 
       FROM files WHERE patient_id = $1 ORDER BY uploaded_at DESC`,
      [targetPatientId]
    );
    return result.rows;
  });

  return success(res, files);
});

// ─── Upload File ──────────────────────────────────────────────
const uploadFile = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { patient_id, title, file_base64, file_name, record_id } = req.body;

  const targetPatientId = role === 'patient' ? userId : patient_id;

  if (!targetPatientId || !file_base64 || !file_name) {
    return error(res, 'Missing required fields (patient_id, file_base64, file_name)', 400);
  }

  // Extract base64 metadata
  const matches = file_base64.match(/^data:([A-Za-z-+\/]+);base64,(.+)$/);
  if (!matches || matches.length !== 3) {
    return error(res, 'Invalid base64 encoding', 400);
  }

  const buffer = Buffer.from(matches[2], 'base64');
  const ext = path.extname(file_name).toLowerCase();

  const fileType = ext === '.pdf' ? 'PDF' :
    (ext === '.jpg' || ext === '.jpeg') ? 'JPG' :
      ext === '.png' ? 'PNG' :
        (ext === '.dcm' || ext === '.dicom') ? 'DICOM' : 'UNKNOWN';

  // In Serverless environments (like Vercel), we cannot write files to disk locally.
  // We will store the base64 string directly in the database's file_url column.
  const fileUrl = file_base64;

  // Insert into database
  const savedFile = await runWithRLS(userId, role, async (client) => {
    const sql = `
      INSERT INTO files (patient_id, record_id, uploaded_by, title, file_url, file_type)
      VALUES ($1, $2, $3, $4, $5, $6)
      RETURNING *
    `;
    const result = await client.query(sql, [
      targetPatientId,
      record_id || null,
      userId,
      title || file_name,
      fileUrl,
      fileType
    ]);
    return result.rows[0];
  });

  return success(res, savedFile, 'File uploaded successfully', 201);
});

// ─── Delete File ──────────────────────────────────────────────
const deleteFile = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { id: fileId } = req.params;

  const deletedFile = await runWithRLS(userId, role, async (client) => {
    // Delete query leveraging RLS (patient_can_manage_own_files / doctor_can_manage_files)
    const sql = `DELETE FROM files WHERE id = $1 RETURNING file_url`;
    const result = await client.query(sql, [fileId]);
    return result.rows[0];
  });

  if (!deletedFile) {
    return error(res, 'File not found or unauthorized to delete', 404);
  }

  return success(res, null, 'File deleted successfully');
});

module.exports = {
  getFiles,
  uploadFile,
  deleteFile
};
