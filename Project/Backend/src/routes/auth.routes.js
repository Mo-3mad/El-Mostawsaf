const router     = require('express').Router();
const controller = require('../controllers/auth.controller');
const auth       = require('../middleware/auth');

// Public routes
router.post('/register-init', controller.registerInit);
router.post('/register', controller.register);
router.post('/login',    controller.login);
router.post('/verify-login', controller.verifyLogin);
router.post('/forgot-password', controller.forgotPassword);
router.post('/verify-otp',      controller.verifyOtp);
router.post('/reset-password',  controller.resetPassword);

// Protected route
router.get('/me', auth, controller.getMe);
router.post('/toggle-2fa', auth, controller.toggle2FA);
router.post('/send-2fa-setup-otp', auth, controller.send2FASetupOtp);
router.post('/verify-2fa-setup-otp', auth, controller.verify2FASetupOtp);

module.exports = router;