const express = require('express');
const router  = express.Router();
const auth    = require('../middleware/auth');
const rls     = require('../middleware/rls');
const {
  registerDevice,
  getMyDevices,
  syncVitals,
  getPatientVitals,
  createWearableAnalysis,
  getPatientWearableAnalyses,
  deleteWearableAnalysis,
} = require('../controllers/wearables.controller');

// All wearable routes are protected
router.use(auth);

router.post('/devices', registerDevice);
router.get('/devices', getMyDevices);
router.post('/sync', syncVitals);
router.get('/patient/:patientId', getPatientVitals);
router.post('/analyses', createWearableAnalysis);
router.get('/analyses/patient/:patientId', getPatientWearableAnalyses);
router.delete('/analyses/:id', deleteWearableAnalysis);

module.exports = router;
