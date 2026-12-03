const router = require('express').Router();
const adminController = require('../controllers/admin.controller');

router.get('/public', adminController.getPublicSettings);

module.exports = router;
