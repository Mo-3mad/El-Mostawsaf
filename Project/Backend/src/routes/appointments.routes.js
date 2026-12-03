const router     = require('express').Router();
const controller = require('../controllers/appointments.controller');

/**
 * Appointments Routes
 * Base: /api/appointments
 * ─────────────────────────────────────────────────────────────
 * GET    /api/appointments              → All appointments (with filters)
 * GET    /api/appointments/:id          → One appointment
 * POST   /api/appointments              → Create new appointment
 * PATCH  /api/appointments/:id          → Update appointment
 * PATCH  /api/appointments/:id/status   → Change status
 * DELETE /api/appointments/:id          → Cancel appointment
 */

router.get   ('/',              controller.getAppointments);
router.get   ('/:id',          controller.getAppointmentById);
router.post  ('/',              controller.createAppointment);
router.patch ('/:id',          controller.updateAppointment);
router.patch ('/:id/status',   controller.updateStatus);
router.delete('/:id',          controller.cancelAppointment);

module.exports = router;