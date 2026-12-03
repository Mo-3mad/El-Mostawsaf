const router = require('express').Router();
const controller = require('../controllers/patients.controller');

router.get('/history', controller.getPatientHistory);
router.post('/history', controller.savePatientHistory);
router.get('/', controller.getPatients);
router.get('/:id', controller.getPatientDetails);
router.get('/:id/summary', controller.getPatientSummary);
router.get('/:id/history', controller.getPatientHistoryByDoctor);
router.put('/:id/history', controller.savePatientHistoryByDoctor);
module.exports = router;