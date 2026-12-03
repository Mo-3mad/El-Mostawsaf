const { pool, runWithRLS } = require('../config/db');
const queries              = require('../queries/admin.queries');
const doctorQueries        = require('../queries/doctors.queries');
const { success, error }   = require('../utils/apiResponse');
const bcrypt               = require('bcryptjs');
const asyncHandler         = require('../middleware/asyncHandler');

// ─── Middleware: Admin Only ───────────────────────────────────
const adminOnly = (req, res, next) => {
  if (req.user.role !== 'admin') {
    return error(res, 'Access denied — Admin only', 403);
  }
  next();
};

// ─── GET /api/admin/stats ─────────────────────────────────────
const getStats = asyncHandler(async (req, res) => {
  const { id, role } = req.user;

  const stats = await runWithRLS(id, role, async (client) => {
    return queries.getSystemStats(client);
  });

  return success(res, {
    users: {
      doctors:  parseInt(stats.total_doctors),
      patients: parseInt(stats.total_patients),
      admins:   parseInt(stats.total_admins),
      total:    parseInt(stats.total_doctors) + parseInt(stats.total_patients) + parseInt(stats.total_admins),
    },
    appointments: {
      total:     parseInt(stats.total_appointments),
      scheduled: parseInt(stats.scheduled_appointments),
      completed: parseInt(stats.completed_appointments),
      cancelled: parseInt(stats.cancelled_appointments),
    },
    records:               parseInt(stats.total_records),
    unread_notifications:  parseInt(stats.unread_notifications),
    specializations:       parseInt(stats.total_specializations),
  });
});

// ─── GET /api/admin/users ─────────────────────────────────────
const getUsers = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const { role: filterRole, is_deleted, search, limit, offset } = req.query;

  const users = await runWithRLS(id, role, async (client) => {
    return queries.getAllUsers(client, {
      role:   filterRole,
      is_deleted: is_deleted === 'true',
      search: search || '',
      limit:  parseInt(limit)  || 50,
      offset: parseInt(offset) || 0,
    });
  });

  const formatted = users.map(u => ({
    id:             u.id,
    name:           u.full_name,
    initial:        u.full_name.charAt(0).toUpperCase(),
    email:          u.email,
    phone:          u.phone,
    role:           u.role,
    is_active:      u.is_active,
    profile_photo:  u.profile_photo,
    specialization: u.specialization || null,
    created_at:     u.created_at,
    joined:         new Date(u.created_at).toLocaleDateString('en-US', {
                      year: 'numeric', month: 'short', day: 'numeric'
                    }),
  }));

  return success(res, formatted);
});

// ─── GET /api/admin/appointments ──────────────────────────────
const getAppointments = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const { status, date, search, limit, offset } = req.query;

  const appointments = await runWithRLS(id, role, async (client) => {
    return queries.getAllAppointments(client, {
      status,
      date,
      search,
      limit:  parseInt(limit)  || 50,
      offset: parseInt(offset) || 0,
    });
  });

  const formatted = appointments.map(a => ({
    id:           a.id,
    date:         new Date(a.appointment_time).toLocaleDateString('en-US', {
                    timeZone: 'Africa/Cairo',
                    year: 'numeric', month: 'short', day: 'numeric'
                  }),
    time:         new Date(a.appointment_time).toLocaleTimeString('en-US', {
                    timeZone: 'Africa/Cairo',
                    hour: '2-digit', minute: '2-digit', hour12: true
                  }),
    appointment_time: a.appointment_time,
    duration:     a.duration_minutes,
    status:       a.status,
    notes:        a.notes || '',
    type:         a.appointment_type || 'disclosure',
    doctor_id:    a.doctor_id,
    doctor:  { 
      name: a.doctor_name,  
      initial: a.doctor_name.charAt(0).toUpperCase(),
      profile_photo: a.doctor_photo
    },
    patient: { 
      id: a.patient_id,
      name: a.patient_name, 
      initial: a.patient_name.charAt(0).toUpperCase(), 
      phone: a.patient_phone,
      profile_photo: a.patient_photo
    },
  }));

  return success(res, formatted);
});

// ─── PATCH /api/admin/users/:id/toggle ───────────────────────
const toggleUser = asyncHandler(async (req, res) => {
  const { id: adminId, role } = req.user;
  const { id: userId }        = req.params;

  const updated = await runWithRLS(adminId, role, async (client) => {
    return queries.toggleUserActive(client, userId);
  });

  if (!updated) return error(res, 'User not found or cannot modify admin', 404);

  return success(res, updated, `User ${updated.is_active ? 'activated' : 'deactivated'} successfully`);
});

// ─── GET /api/admin/activity ──────────────────────────────────
const getActivity = asyncHandler(async (req, res) => {
  const { id, role } = req.user;

  const activity = await runWithRLS(id, role, async (client) => {
    return queries.getRecentActivity(client);
  });

  return success(res, activity);
});


// ─── GET /api/admin/settings ──────────────────────────────────
const getSettings = asyncHandler(async (req, res) => {
  const { id, role } = req.user;

  const settings = await runWithRLS(id, role, async (client) => {
    return queries.getSettings(client);
  });

  return success(res, settings);
});

// ─── GET /api/settings/public ──────────────────────────────────
const getPublicSettings = asyncHandler(async (req, res) => {
  // Public endpoint - bypass RLS by using pool directly since system_settings has no user association
  const result = await pool.query(`SELECT key, value FROM system_settings`);
  
  // Only return safe public settings
  const publicKeys = ['maintenance_mode_enabled', 'telemedicine_enabled'];
  const safeSettings = result.rows.filter(s => publicKeys.includes(s.key));
  
  return success(res, safeSettings);
});

// ─── PUT /api/admin/settings ──────────────────────────────────
const updateSettings = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const updates = req.body; // Expecting an array of {key, value}

  if (!Array.isArray(updates)) {
    return error(res, 'Updates must be an array of objects with key and value properties', 400);
  }

  const updatedSettings = await runWithRLS(id, role, async (client) => {
    const results = [];
    for (const update of updates) {
      if (update.key && update.value !== undefined) {
        const result = await queries.updateSetting(client, update.key, String(update.value));
        results.push(result);
      }
    }
    return results;
  });

  return success(res, updatedSettings, 'Settings updated successfully');
});

// ─── PUT /api/admin/doctors/:id/availability ──────────────────
const setDoctorAvailability = asyncHandler(async (req, res) => {
  const { id, role } = req.user; // admin
  const doctorId = req.params.id;
  const { schedule } = req.body;

  if (!schedule || !Array.isArray(schedule)) {
    return error(res, 'Schedule must be an array', 400);
  }

  await runWithRLS(id, role, async (client) => {
    // Validate if user is actually a doctor
    const doctor = await doctorQueries.getDoctorById(client, doctorId);
    if (!doctor) throw new Error('Doctor not found');

    await doctorQueries.updateDoctorAvailability(client, doctorId, schedule);
  });

  return success(res, { message: 'Doctor availability updated successfully' });
});

// ─── PATCH /api/admin/appointments/:id/status ─────────────────
const updateAppointmentStatus = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const appointmentId = req.params.id;
  const { status } = req.body;

  const VALID_STATUSES = ['scheduled', 'completed', 'cancelled', 'ignored'];
  if (!status || !VALID_STATUSES.includes(status)) {
    return error(res, `Status must be one of: ${VALID_STATUSES.join(', ')}`, 400);
  }

  const updated = await runWithRLS(id, role, async (client) => {
    return queries.updateAppointmentStatus(client, appointmentId, status);
  });

  if (!updated) return error(res, 'Appointment not found', 404);
  return success(res, updated, 'Appointment status updated successfully');
});

// ─── PATCH /api/admin/appointments/:id/reschedule ───────────────
const rescheduleAppointment = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const appointmentId = req.params.id;
  const { appointment_time, duration_minutes } = req.body;

  if (!appointment_time || !duration_minutes) {
    return error(res, 'appointment_time and duration_minutes are required', 400);
  }

  const updated = await runWithRLS(id, role, async (client) => {
    return queries.rescheduleAppointment(client, appointmentId, appointment_time, duration_minutes);
  });

  if (!updated) return error(res, 'Appointment not found', 404);
  return success(res, updated, 'Appointment rescheduled successfully');
});

// ─── DELETE /api/admin/appointments/:id ───────────────────────
const deleteAppointment = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const appointmentId = req.params.id;

  const deleted = await runWithRLS(id, role, async (client) => {
    return queries.deleteAppointment(client, appointmentId);
  });

  if (!deleted) return error(res, 'Appointment not found', 404);
  return success(res, null, 'Appointment deleted successfully');
});

// ─── DELETE /api/admin/users/:id ──────────────────────────────────
const deleteUser = asyncHandler(async (req, res) => {
  const { id: adminId, role } = req.user;
  const { id: userId }        = req.params;

  const deleted = await runWithRLS(adminId, role, async (client) => {
    return queries.deleteUser(client, userId);
  });

  if (!deleted) return error(res, 'User not found or cannot delete admin', 404);

  return success(res, null, 'User deleted successfully');
});

// ─── PATCH /api/admin/users/:id/restore ───────────────────────────────
const restoreUser = asyncHandler(async (req, res) => {
  const { id: adminId, role } = req.user;
  const { id: userId }        = req.params;
  const { full_name, email, phone, password } = req.body;

  if (!full_name || !email || !phone || !password) {
    return error(res, 'Full name, email, phone, and password are required to restore a user.', 400);
  }

  const salt = await bcrypt.genSalt(10);
  const password_hash = await bcrypt.hash(password, salt);

  const data = {
    full_name,
    email,
    phone,
    password_hash
  };

  const restored = await runWithRLS(adminId, role, async (client) => {
    return queries.restoreUser(client, userId, data);
  });

  if (!restored) return error(res, 'User not found or not deleted', 404);

  return success(res, null, 'User restored successfully');
});

// ─── PUT /api/admin/users/:id ──────────────────────────────────────
const updateUser = asyncHandler(async (req, res) => {
  const { id: adminId, role } = req.user;
  const { id: userId }        = req.params;
  const data = req.body;

  const updated = await runWithRLS(adminId, role, async (client) => {
    return queries.updateUser(client, userId, data);
  });

  if (!updated) return error(res, 'User not found or nothing to update', 404);

  return success(res, updated, 'User updated successfully');
});

const getUserFullProfile = asyncHandler(async (req, res) => {
  const { id: adminId, role } = req.user;
  const { id: userId } = req.params;

  const profile = await runWithRLS(adminId, role, async (client) => {
    return queries.getUserFullProfile(client, userId);
  });

  if (profile) {
    // Fetch AI reports using patient context just like the doctor portal does
    // This ensures that any view logic (like decryption or mapping) in v_patient_ai_analysis is applied
    const aiQueries = require('../queries/ai_analysis.queries');
    const aiReports = await runWithRLS(userId, 'patient', async (client) => {
      return aiQueries.getPatientAIAnalysis(client);
    });
    profile.ai_reports = aiReports;
  }

  if (!profile) return error(res, 'User not found', 404);

  return success(res, profile);
});

module.exports = { adminOnly, getStats, getUsers, getAppointments, toggleUser, deleteUser, restoreUser, getActivity, getSettings, getPublicSettings, updateSettings, setDoctorAvailability, updateAppointmentStatus, rescheduleAppointment, deleteAppointment, updateUser, getUserFullProfile };