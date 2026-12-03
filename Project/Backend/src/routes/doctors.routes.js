const router     = require('express').Router();
const controller = require('../controllers/doctors.controller');
const auth = require('../middleware/auth');

/**
 * Doctors Routes — Public (Patient can view them without login)
 * Base: /api/doctors
 * ─────────────────────────────────────────────────────
 * GET /api/doctors                    → Doctors list
 * GET /api/doctors/specializations    → Specializations
 * GET /api/doctors/:id                → One doctor
 * GET /api/doctors/:id/slots?date=    → Available slots
 */

router.get('/',                    controller.getDoctors);
router.get('/specializations',     controller.getSpecializations);
router.get('/:id',                 controller.getDoctorById);
router.get('/:id/slots',           controller.getDoctorSlots);

// ─── Protected Routes (Doctor Only) ───────────────────────────
router.put('/availability', auth, controller.setMyAvailability);

module.exports = router;