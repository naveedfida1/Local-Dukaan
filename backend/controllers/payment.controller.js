const { HTTP_STATUS, PAYMENT_STATUS, ROLES } = require('../utils/constants');
const {
  buildSuccessResponse,
  paginateArray,
  parsePagination,
} = require('../utils/helpers');
const { AppError, asyncHandler } = require('../middleware/errorHandler');
const OrderModel = require('../models/Order');
const paymentService = require('../services/payment.service');
const notificationService = require('../services/notification.service');

/**
 * POST /api/payments/initiate
 */
const initiatePayment = asyncHandler(async (req, res) => {
  const { orderId, paymentMethod, customerPhone, cnicLast6, email } = req.body;
  const order = await OrderModel.findById(orderId);

  if (!order) {
    throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
  }

  if (order.customerId !== req.user.uid && req.user.role !== ROLES.ADMIN) {
    throw new AppError('Not authorized to initiate payment for this order', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  const result = await paymentService.initiatePayment({
    order,
    paymentMethod,
    customerPhone: customerPhone || order.customerPhone || req.user.phone,
    cnicLast6,
    email: email || req.user.email,
  });

  return buildSuccessResponse(res, {
    message: 'Payment initiated successfully',
    data: result,
  });
});

/**
 * POST /api/payments/jazzcash/callback
 */
const jazzCashCallback = asyncHandler(async (req, res) => {
  const result = await paymentService.verifyJazzCashCallback(req.body);

  if (result.paid && result.payment?.orderId) {
    const order = await OrderModel.findById(result.payment.orderId);
    if (order) {
      await notificationService.sendPushToUser({
        userId: order.customerId,
        title: 'Payment Received',
        body: `Your JazzCash payment of Rs. ${order.totalAmount} for Order ${order.orderNumber} succeeded.`,
        type: 'payment_success',
        data: { orderId: order.id, paymentStatus: PAYMENT_STATUS.PAID },
      });
    }
  }

  return buildSuccessResponse(res, {
    message: result.paid ? 'JazzCash payment verified and confirmed' : 'JazzCash payment marked as failed',
    data: result,
  });
});

/**
 * POST /api/payments/easypaisa/callback
 */
const easyPaisaCallback = asyncHandler(async (req, res) => {
  const result = await paymentService.verifyEasyPaisaCallback(req.body);

  if (result.paid && result.payment?.orderId) {
    const order = await OrderModel.findById(result.payment.orderId);
    if (order) {
      await notificationService.sendPushToUser({
        userId: order.customerId,
        title: 'Payment Received',
        body: `Your EasyPaisa payment of Rs. ${order.totalAmount} for Order ${order.orderNumber} succeeded.`,
        type: 'payment_success',
        data: { orderId: order.id, paymentStatus: PAYMENT_STATUS.PAID },
      });
    }
  }

  return buildSuccessResponse(res, {
    message: result.paid ? 'EasyPaisa payment verified and confirmed' : 'EasyPaisa payment marked as failed',
    data: result,
  });
});

/**
 * GET /api/payments/:orderId/status
 */
const getPaymentStatus = asyncHandler(async (req, res) => {
  const order = await OrderModel.findById(req.params.orderId);
  if (!order) {
    throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
  }

  const isAllowed =
    req.user.role === ROLES.ADMIN ||
    order.customerId === req.user.uid ||
    order.vendorId === req.user.uid;

  if (!isAllowed) {
    throw new AppError('Not authorized to view payment status for this order', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  const transactions = await paymentService.getPaymentByOrderId(order.id);

  return buildSuccessResponse(res, {
    message: 'Payment status fetched successfully',
    data: {
      orderId: order.id,
      orderNumber: order.orderNumber,
      paymentMethod: order.paymentMethod,
      paymentStatus: order.paymentStatus,
      totalAmount: order.totalAmount,
      transactions,
    },
  });
});

/**
 * GET /api/payments/history
 */
const getPaymentHistory = asyncHandler(async (req, res) => {
  const { status } = req.query;
  const { page, limit } = parsePagination(req.query);

  const filter = { status };
  if (req.user.role === ROLES.ADMIN) {
    if (req.query.customerId) filter.customerId = req.query.customerId;
    if (req.query.vendorId) filter.vendorId = req.query.vendorId;
  } else if (req.user.role === ROLES.VENDOR) {
    filter.vendorId = req.user.uid;
  } else {
    filter.customerId = req.user.uid;
  }

  const payments = await paymentService.getPaymentHistory(filter);
  const { items, pagination } = paginateArray(payments, page, limit);

  return buildSuccessResponse(res, {
    message: 'Payment history fetched successfully',
    data: items,
    meta: { pagination },
  });
});

/**
 * POST /api/payments/:orderId/refund
 */
const refundPayment = asyncHandler(async (req, res) => {
  const { orderId } = req.params;
  const { reason } = req.body;

  const order = await OrderModel.findById(orderId);
  if (!order) {
    throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
  }

  const refunded = await paymentService.refundOrderPayment({
    orderId,
    reason,
    refundedBy: req.user.uid,
  });

  await notificationService.sendPushToUser({
    userId: order.customerId,
    title: 'Refund Processed',
    body: `Your payment of Rs. ${order.totalAmount} for Order ${order.orderNumber} has been refunded.`,
    type: 'payment_refunded',
    data: { orderId: order.id, paymentStatus: PAYMENT_STATUS.REFUNDED },
  });

  return buildSuccessResponse(res, {
    message: 'Payment refunded successfully',
    data: refunded,
  });
});

module.exports = {
  initiatePayment,
  jazzCashCallback,
  easyPaisaCallback,
  getPaymentStatus,
  getPaymentHistory,
  refundPayment,
};
