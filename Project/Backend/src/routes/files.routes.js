const express = require('express');
const router = express.Router();
const auth = require('../middleware/auth');
const { getFiles, uploadFile, deleteFile } = require('../controllers/files.controller');

router.use(auth);

// Patient endpoint
router.get('/', getFiles);

// Doctor endpoint (specify patient)
router.get('/:patientId', getFiles);

router.post('/', uploadFile);
router.delete('/:id', deleteFile);

module.exports = router;
