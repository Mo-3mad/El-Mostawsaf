const router = require('express').Router();
const agoraController = require('../controllers/agora.controller');

// GET /api/agora/token
router.get('/token', agoraController.generateToken);

module.exports = router;
