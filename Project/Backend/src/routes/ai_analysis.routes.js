const express = require('express');
const router  = express.Router();
const auth    = require('../middleware/auth');
const {
  getReports,
  reviewReport,
  createReport,
  deleteReport,
} = require('../controllers/ai_analysis.controller');

// All AI analysis routes are protected
router.use(auth);

router.get('/reports', getReports);
router.post('/reports', createReport);
router.put('/reports/:id/review', reviewReport);
router.delete('/reports/:id', deleteReport);

module.exports = router;
