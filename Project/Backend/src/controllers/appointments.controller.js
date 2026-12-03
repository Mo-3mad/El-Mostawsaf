const { runWithRLS }     = require('../config/db');
const queries            = require('../queries/appointments.queries');
const notifQueries       = require('../queries/notifications.queries');
const { success, error } = require('../utils/apiResponse');
const asyncHandler       = require('../middleware/asyncHandler');

// ─── GET /api/appointments ────────────────────────────────────
const getAppointments = asyncHandler(async (req, res) => {
  // 🌟 Key modification: we received userId and role flexibly to support patients and doctors with RLS
  const { id: userId, role } = req.user;
  const { status, date, search, limit, offset } = req.query;

  const appointments = await runWithRLS(userId, role, async (client) => {
    // Pass variables to database with the correct Role context to prevent 401 from Row Level Security
    return queries.getAppointments(client, userId, {
      status,
      date,
      search,
      limit:  parseInt(limit)  || 20,
      offset: parseInt(offset) || 0,
      role, // role passed to support patient filtering
    });
  });

  // Fallback protection if RLS returns empty array so the app doesn't crash in map
  const safeAppointments = appointments || [];

  const formatted = safeAppointments.map((a) => ({
    id:           a.id,
    time:         new Date(a.appointment_time).toLocaleTimeString('en-US', {
                    timeZone: 'Africa/Cairo',
                    hour: '2-digit', minute: '2-digit', hour12: true,
                  }),
    date:         new Date(a.appointment_time).toLocaleDateString('en-US', {
                    timeZone: 'Africa/Cairo',
                    year: 'numeric', month: 'short', day: 'numeric',
                  }),
    appointment_time: a.appointment_time,
    duration:     a.duration_minutes,
    status:       a.status,
    notes:        a.notes || '',
    type:         a.appointment_type || 'disclosure',
    patient: {
      id:      a.patient_id,
      name:    a.patient_name || 'My Appointment',
      phone:   a.patient_phone || '',
      profile_photo: a.patient_photo,
      initial: a.patient_name ? a.patient_name.charAt(0).toUpperCase() : 'M',
    },
    doctor_id:        a.doctor_id,
    doctor_name:      a.doctor_name || 'Doctor',
    specialty:        a.specialty || 'General',
    doctor_image_url: a.doctor_photo || a.doctor_image_url || '',
    consultation_fee: a.consultation_fee ? parseFloat(a.consultation_fee) : 50.0,
  }));

  return success(res, formatted);
});

// ─── GET /api/appointments/:id ────────────────────────────────
const getAppointmentById = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { id } = req.params;

  const appointment = await runWithRLS(userId, role, async (client) => {
    return queries.getAppointmentById(client, id, userId, role);
  });

  if (!appointment) return error(res, 'Appointment not found', 404);
  
  appointment.doctor_image_url = appointment.doctor_photo || appointment.doctor_image_url || '';
  
  return success(res, appointment);
});

// ─── POST /api/appointments ───────────────────────────────────
const createAppointment = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { patient_id, doctor_id, appointment_time, duration_minutes, notes, appointment_type } = req.body;

  // If doctor is creating the appointment, they can book it for themselves if no doctor_id is sent, otherwise admin specifies it. Patient always specifies
  const targetDoctorId = role === 'doctor' ? (doctor_id || userId) : doctor_id;
  // Patient books for themselves only unless admin books for them
  const targetPatientId = role === 'patient' ? userId : patient_id;

  if (!targetPatientId || !targetDoctorId || !appointment_time) {
    return error(res, 'patient_id, doctor_id and appointment_time are required', 400);
  }

  const appointment = await runWithRLS(userId, role, async (client) => {
    // Ensure patient exists
    const patient = await queries.getPatientById(client, targetPatientId);
    if (!patient) {
      throw Object.assign(new Error('Patient not found'), { statusCode: 404 });
    }

    // Ensure the slot is not booked for the chosen doctor
    const isAvailable = await queries.checkSlotAvailable(
      client, targetDoctorId, appointment_time, duration_minutes || 30
    );
    if (!isAvailable) {
      throw Object.assign(
        new Error('This time slot is already booked'),
        { statusCode: 409 }
      );
    }

    // Creates the appointment and notifications together in the same Transaction
    return queries.createAppointmentWithNotification(client, {
      patient_id: targetPatientId,
      doctor_id:  targetDoctorId,
      appointment_time,
      duration_minutes: duration_minutes || 30,
      notes,
      appointment_type: appointment_type || 'disclosure'
    }, notifQueries);
  });

  return success(res, appointment, 'Appointment created successfully', 201);
});

// ─── PATCH /api/appointments/:id ──────────────────────────────
const updateAppointment = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { id } = req.params;
  const { appointment_time, duration_minutes, notes, status, doctor_id } = req.body;

  const targetDoctorId = role === 'doctor' ? userId : (doctor_id || userId);

  const updated = await runWithRLS(userId, role, async (client) => {
    if (appointment_time) {
      const isAvailable = await queries.checkSlotAvailable(
        client, targetDoctorId, appointment_time, duration_minutes || 30, parseInt(id)
      );
      if (!isAvailable) {
        throw Object.assign(
          new Error('This time slot is already booked'),
          { statusCode: 409 }
        );
      }
    }

    return queries.updateAppointment(client, id, userId, role, {
      appointment_time,
      duration_minutes,
      notes,
      status,
    });
  });

  if (!updated) return error(res, 'Appointment not found', 404);
  return success(res, updated, 'Appointment updated successfully');
});

// ─── PATCH /api/appointments/:id/status ──────────────────────
const updateStatus = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { id } = req.params;
  const { status } = req.body;

  const VALID_STATUSES = ['scheduled', 'completed', 'cancelled', 'ignored'];
  if (!status || !VALID_STATUSES.includes(status)) {
    return error(res, `Status must be one of: ${VALID_STATUSES.join(', ')}`, 400);
  }

  const updated = await runWithRLS(userId, role, async (client) => {
    return queries.updateAppointmentStatus(client, id, userId, role, status);
  });

  if (!updated) return error(res, 'Appointment not found', 404);
  return success(res, updated, `Appointment marked as ${status}`);
});

// ─── DELETE /api/appointments/:id ────────────────────────────
const cancelAppointment = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { id } = req.params;

  const cancelled = await runWithRLS(userId, role, async (client) => {
    return queries.cancelAppointment(client, id, userId, role);
  });

  if (!cancelled) {
    return error(res, 'Appointment not found or already cancelled', 404);
  }

  return success(res, cancelled, 'Appointment cancelled successfully');
});

module.exports = {
  getAppointments,
  getAppointmentById,
  createAppointment,
  updateAppointment,
  updateStatus,
  cancelAppointment,
};