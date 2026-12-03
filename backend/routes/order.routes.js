const express = require('express');
const orderController = require('../controllers/order.controller');
const { requireVendor, verifyToken } = require('../middleware/auth');
const { orderLimiter, webhookLimiter } = require('../middleware/rateLimiter');
const {
  cancelOrderValidator,
  createOrderValidator,
  updateOrderStatusValidator,
} = require('../utils/validators');

const router = express.Router();

// Zero-Tech Vendor Relay Webhooks (must precede /:id routes)
router.get('/relay/whatsapp/webhook', webhookLimiter, orderController.verifyWhatsAppWebhook);
router.post('/relay/whatsapp/webhook', webhookLimiter, orderController.handleWhatsAppWebhook);
router.post('/relay/twilio/gather', webhookLimiter, orderController.handleTwilioGatherWebhook);
router.post('/relay/twilio/status', webhookLimiter, orderController.handleTwilioStatusWebhook);

// Order CRUD & Lifecycle
router.post('/', orderLimiter, verifyToken, createOrderValidator, orderController.createOrder);
router.get('/', verifyToken, orderController.listOrders);
router.get('/:id', verifyToken, orderController.getOrderById);
router.patch(
  '/:id/status',
  verifyToken,
  requireVendor,
  updateOrderStatusValidator,
  orderController.updateOrderStatus
);
router.post('/:id/cancel', verifyToken, cancelOrderValidator, orderController.cancelOrder);
router.get('/:id/relay-logs', verifyToken, requireVendor, orderController.getOrderRelayLogs);

module.exports = router;
