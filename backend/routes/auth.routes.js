const express = require('express');
const authController = require('../controllers/auth.controller');
const { verifyToken } = require('../middleware/auth');
const { authLimiter } = require('../middleware/rateLimiter');
const {
  fcmTokenValidator,
  loginVerifyValidator,
  registerValidator,
  updateProfileValidator,
} = require('../utils/validators');

const router = express.Router();

router.post('/register', authLimiter, verifyToken, registerValidator, authController.register);
router.post('/login', authLimiter, verifyToken, loginVerifyValidator, authController.login);
router.get('/me', verifyToken, authController.getMe);
router.put('/profile', verifyToken, updateProfileValidator, authController.updateProfile);
router.put('/fcm-token', verifyToken, fcmTokenValidator, authController.updateFcmToken);
router.post('/logout', verifyToken, authController.logout);

module.exports = router;
