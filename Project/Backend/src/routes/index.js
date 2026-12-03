const router = require('express').Router();
const auth = require('../middleware/auth');
const rls = require('../middleware/rls');

// ─── Public ───────────────────────────────────────────────────
router.use('/', require('./ai.routes'));
router.use('/auth', require('./auth.routes'));
router.use('/doctors', require('./doctors.routes'));
router.use('/agora', require('./agora.routes'));
router.use('/settings', require('./public_settings.routes'));

// ─── Protected ────────────────────────────────────────────────
router.use('/dashboard', auth, rls, require('./dashboard.routes'));
router.use('/appointments', auth, rls, require('./appointments.routes'));
router.use('/patients', auth, rls, require('./patients.routes'));
router.use('/settings', auth, rls, require('./settings.routes'));
router.use('/notifications', auth, rls, require('./notifications.routes'));
router.use('/records', auth, rls, require('./medical_records.routes'));
router.use('/wearables', auth, rls, require('./wearables.routes'));
router.use('/ai-analysis', auth, rls, require('./ai_analysis.routes'));
router.use('/chat-sessions', auth, rls, require('./chat.routes'));
router.use('/files', auth, rls, require('./files.routes'));


router.use('/admin', auth, rls, require('./admin.routes'));

module.exports = router;