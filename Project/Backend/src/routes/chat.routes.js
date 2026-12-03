const express = require('express');
const router  = express.Router();
const auth    = require('../middleware/auth');
const {
  getSessions,
  getMessages,
  createSession,
  sendMessage,
  deleteSession,
} = require('../controllers/chat.controller');

// All chat routes are protected
router.use(auth);

router.get('/', getSessions);
router.post('/', createSession);
router.get('/:sessionId/messages', getMessages);
router.post('/:sessionId/messages', sendMessage);
router.delete('/:sessionId', deleteSession);

module.exports = router;

