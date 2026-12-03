const { pool }           = require('../config/db');
const queries            = require('../queries/doctors.queries');
const notifQueries       = require('../queries/notifications.queries');
const { success, error } = require('../utils/apiResponse');
const asyncHandler       = require('../middleware/asyncHandler');

// ─── GET /api/doctors ─────────────────────────────────────────
const getDoctors = asyncHandler(async (req, res) => {
  const { specialization_id, search, limit = 20, offset = 0 } = req.query;

  const client = await pool.connect();
  try {
    const doctors = await queries.getDoctors(client, { specialization_id, search, limit, offset });

    const formatted = doctors.map(d => ({
      id:              d.id,
      name:            d.full_name,
      initial:         d.full_name.charAt(0).toUpperCase(),
      phone:           d.phone,
      specialization:  d.specialization || 'General',
      specialization_id: d.specialization_id,
      profile_image_url: d.profile_photo || d.profile_image_url || '',
      consultation_fee:  d.consultation_fee,
      average_rating:    d.average_rating,
      total_reviews:     d.total_reviews,
      total_completed: parseInt(d.total_completed) || 0,
      todays_count:    parseInt(d.todays_count)    || 0,
      years_of_experience: d.years_of_experience,
      career_start_date: d.career_start_date,
    }));

    return success(res, formatted);
  } finally {
    client.release();
  }
});

// ─── GET /api/doctors/specializations ────────────────────────
const getSpecializations = asyncHandler(async (req, res) => {
  const client = await pool.connect();
  try {
    const specs = await queries.getAllSpecializations(client);
    return success(res, specs);
  } finally {
    client.release();
  }
});

// ─── GET /api/doctors/:id ─────────────────────────────────────
const getDoctorById = asyncHandler(async (req, res) => {
  const { id } = req.params;

  const client = await pool.connect();
  try {
    const doctor = await queries.getDoctorById(client, id);
    if (!doctor) return error(res, 'Doctor not found', 404);
    
    doctor.profile_image_url = doctor.profile_photo || doctor.profile_image_url || '';
    
    return success(res, doctor);
  } finally {
    client.release();
  }
});

// ─── GET /api/doctors/:id/slots?date=2026-03-28 ───────────────
const getDoctorSlots = asyncHandler(async (req, res) => {
  const { id }   = req.params;
  const { date } = req.query;

  if (!date) return error(res, 'date query param is required (YYYY-MM-DD)', 400);

  const client = await pool.connect();
  try {
    // Verify the doctor exists
    const doctor = await queries.getDoctorById(client, id);
    if (!doctor) return error(res, 'Doctor not found', 404);

    const slots = await queries.getDoctorAvailableSlots(client, id, date);
    return success(res, { doctor, date, slots });
  } finally {
    client.release();
  }
});

// ─── PUT /api/doctors/availability ──────────────────────────────
const setMyAvailability = asyncHandler(async (req, res) => {
  const doctorId = req.user.id;
  if (req.user.role !== 'doctor') return error(res, 'Only doctors can set their availability', 403);
  
  const { schedule } = req.body;
  if (!schedule || !Array.isArray(schedule)) {
    return error(res, 'Schedule must be an array', 400);
  }

  const client = await pool.connect();
  try {
    await queries.updateDoctorAvailability(client, doctorId, schedule);
    return success(res, { message: 'Availability updated successfully' });
  } finally {
    client.release();
  }
});

module.exports = { getDoctors, getDoctorById, getDoctorSlots, getSpecializations, setMyAvailability };