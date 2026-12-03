const express = require('express');
const paymentController = require('../controllers/payment.controller');
const { requireAdmin, verifyToken } = require('../middleware/auth');
const { paymentLimiter, strictLimiter, webhookLimiter } = require('../middleware/rateLimiter');
const { initiatePaymentValidator } = require('../utils/validators');

const router = express.Router();

router.post('/initiate', paymentLimiter, verifyToken, initiatePaymentValidator, paymentController.initiatePayment);
router.post('/jazzcash/callback', webhookLimiter, paymentController.jazzCashCallback);
router.post('/easypaisa/callback', webhookLimiter, paymentController.easyPaisaCallback);
router.get('/history', verifyToken, paymentController.getPaymentHistory);
router.get('/:orderId/status', verifyToken, paymentController.getPaymentStatus);
router.post('/:orderId/refund', strictLimiter, verifyToken, requireAdmin, paymentController.refundPayment);

module.exports = router;
