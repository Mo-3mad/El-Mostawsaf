const router     = require('express').Router();
const controller = require('../controllers/admin.controller');

// All these routes require Admin role
router.use(controller.adminOnly);

router.get  ('/stats',              controller.getStats);
router.get  ('/users',              controller.getUsers);
router.get  ('/appointments',       controller.getAppointments);
router.patch('/appointments/:id/status', controller.updateAppointmentStatus);
router.patch('/appointments/:id/reschedule', controller.rescheduleAppointment);
router.delete('/appointments/:id',    controller.deleteAppointment);
router.put  ('/users/:id',          controller.updateUser);
router.get  ('/users/:id/full-profile', controller.getUserFullProfile);
router.patch('/users/:id/toggle',   controller.toggleUser);
router.delete('/users/:id',         controller.deleteUser);
router.patch('/users/:id/restore',  controller.restoreUser);
router.get  ('/activity',           controller.getActivity);
router.get  ('/settings',           controller.getSettings);
router.put  ('/settings',           controller.updateSettings);
router.put  ('/doctors/:id/availability', controller.setDoctorAvailability);

module.exports = router;