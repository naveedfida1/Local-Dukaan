const { db, FieldValue } = require('../config/firebase');
const {
  COLLECTIONS,
  DEFAULT_DELIVERY_FEE_PKR,
  HTTP_STATUS,
  ORDER_STATUS,
  PAYMENT_METHODS,
  ROLES,
  VENDOR_MODELS,
} = require('../utils/constants');
const {
  buildSuccessResponse,
  calculateOrderTotals,
  normalizeLocation,
  paginateArray,
  parsePagination,
  roundCurrency,
} = require('../utils/helpers');
const { AppError, asyncHandler } = require('../middleware/errorHandler');
const UserModel = require('../models/User');
const VendorModel = require('../models/Vendor');
const OrderModel = require('../models/Order');
const mapsService = require('../services/maps.service');
const notificationService = require('../services/notification.service');
const vendorRelayService = require('../services/vendorRelay.service');
const paymentService = require('../services/payment.service');
const whatsappService = require('../services/whatsapp.service');
const twilioService = require('../services/twilio.service');

/**
 * POST /api/orders
 * Creates an order atomically with Firestore stock deduction and triggers Zero-Tech Relay for managed vendors.
 */
const createOrder = asyncHandler(async (req, res) => {
  const customerId = req.user.uid;
  const { vendorId, items, paymentMethod, deliveryAddress, customerLocation, notes } = req.body;

  const [customer, vendor] = await Promise.all([
    UserModel.findById(customerId),
    VendorModel.findById(vendorId),
  ]);

  if (!vendor || !vendor.isActive) {
    throw new AppError('Vendor not found or currently inactive', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }
  if (!vendor.isOpen) {
    throw new AppError('This shop is currently closed and not accepting orders', HTTP_STATUS.BAD_REQUEST, 'VENDOR_CLOSED');
  }

  let resolvedCustomerLoc = normalizeLocation(customerLocation) || normalizeLocation(customer?.location);
  if (!resolvedCustomerLoc && deliveryAddress) {
    try {
      const geocoded = await mapsService.geocodeAddress(deliveryAddress);
      if (geocoded) resolvedCustomerLoc = { lat: geocoded.lat, lng: geocoded.lng };
    } catch (_err) {
      // Non-fatal if geocoding fails
    }
  }

  if (resolvedCustomerLoc && vendor.location) {
    const distanceKm = mapsService.calculateHaversineDistance(resolvedCustomerLoc, vendor.location);
    if (distanceKm !== null && vendor.deliveryRadius && distanceKm > vendor.deliveryRadius) {
      throw new AppError(
        `Delivery address is ${distanceKm} km away, outside ${vendor.shopName}'s ${vendor.deliveryRadius} km delivery radius`,
        HTTP_STATUS.BAD_REQUEST,
        'OUT_OF_DELIVERY_RADIUS'
      );
    }
  }

  // Merge duplicate productIds in items array cleanly
  const quantityByProduct = new Map();
  for (const item of items) {
    const pid = String(item.productId).trim();
    const qty = Number.parseInt(item.quantity, 10);
    quantityByProduct.set(pid, (quantityByProduct.get(pid) || 0) + qty);
  }

  const orderId = db.collection(COLLECTIONS.ORDERS).doc().id;
  const orderRef = db.collection(COLLECTIONS.ORDERS).doc(orderId);

  let builtOrderPayload = null;

  await db.runTransaction(async (tx) => {
    const productRefs = [...quantityByProduct.keys()].map((pid) =>
      db.collection(COLLECTIONS.PRODUCTS).doc(pid)
    );
    const productSnaps = await Promise.all(productRefs.map((ref) => tx.get(ref)));

    const orderItems = [];
    for (let i = 0; i < productSnaps.length; i += 1) {
      const snap = productSnaps[i];
      const pid = [...quantityByProduct.keys()][i];
      const requestedQty = quantityByProduct.get(pid);

      if (!snap.exists) {
        throw new AppError(`Product '${pid}' not found`, HTTP_STATUS.NOT_FOUND, 'PRODUCT_NOT_FOUND');
      }

      const product = snap.data();
      if (product.vendorId !== vendorId) {
        throw new AppError(
          `Product '${product.name}' does not belong to vendor '${vendor.shopName}'`,
          HTTP_STATUS.BAD_REQUEST,
          'CROSS_VENDOR_ORDER'
        );
      }
      if (!product.isActive || !product.inStock) {
        throw new AppError(
          `Product '${product.name}' is currently out of stock`,
          HTTP_STATUS.BAD_REQUEST,
          'OUT_OF_STOCK'
        );
      }

      const availableQty = Number(product.stockQuantity ?? 0);
      if (availableQty < requestedQty) {
        throw new AppError(
          `Insufficient stock for '${product.name}'. Requested: ${requestedQty}, Available: ${availableQty}`,
          HTTP_STATUS.BAD_REQUEST,
          'INSUFFICIENT_STOCK'
        );
      }

      const newQty = availableQty - requestedQty;
      tx.update(snap.ref, {
        stockQuantity: newQty,
        inStock: newQty > 0,
        updatedAt: FieldValue.serverTimestamp(),
      });

      orderItems.push({
        productId: snap.id,
        name: product.name,
        price: roundCurrency(product.price),
        unit: product.unit,
        quantity: requestedQty,
        subtotal: roundCurrency(Number(product.price) * requestedQty),
        image: product.image || null,
      });
    }

    const deliveryFee =
      req.body.deliveryFee !== undefined ? Number(req.body.deliveryFee) : DEFAULT_DELIVERY_FEE_PKR;
    const totals = calculateOrderTotals({
      items: orderItems,
      managementFeePercent: vendor.managementFee,
      deliveryFee,
      vendorModel: vendor.vendorModel,
    });

    builtOrderPayload = OrderModel.buildOrderData({
      id: orderId,
      customerId,
      customerName: customer?.name || req.user.name || 'Customer',
      customerPhone: customer?.phone || req.user.phone || '',
      vendorId: vendor.uid,
      vendorName: vendor.shopName,
      vendorPhone: vendor.phone,
      vendorModel: vendor.vendorModel,
      items: orderItems,
      subtotal: totals.subtotal,
      deliveryFee: totals.deliveryFee,
      managementFee: totals.managementFee,
      totalAmount: totals.totalAmount,
      paymentMethod,
      deliveryAddress,
      customerLocation: resolvedCustomerLoc,
      vendorLocation: vendor.location,
      notes,
    });

    tx.set(orderRef, builtOrderPayload);
    tx.update(db.collection(COLLECTIONS.VENDORS).doc(vendor.uid), {
      totalOrders: FieldValue.increment(1),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  const createdOrder = await OrderModel.findById(orderId);

  let relayResult = null;
  if (vendor.vendorModel === VENDOR_MODELS.MANAGED) {
    relayResult = await vendorRelayService.triggerOrderRelay(createdOrder, vendor);
  } else {
    await notificationService.notifyOrderCreated({ order: createdOrder, vendor });
  }

  let paymentInit = null;
  if (paymentMethod === PAYMENT_METHODS.COD) {
    paymentInit = await paymentService.initiateCODPayment({ order: createdOrder });
  }

  const freshOrder = await OrderModel.findById(orderId);

  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.CREATED,
    message: 'Order placed successfully',
    data: {
      order: freshOrder,
      relay: relayResult,
      payment: paymentInit?.payment || null,
    },
  });
});

/**
 * GET /api/orders
 */
const listOrders = asyncHandler(async (req, res) => {
  const { status } = req.query;
  const { page, limit } = parsePagination(req.query);

  const filters = { status };
  if (req.user.role === ROLES.ADMIN) {
    if (req.query.vendorId) filters.vendorId = req.query.vendorId;
    if (req.query.customerId) filters.customerId = req.query.customerId;
  } else if (req.user.role === ROLES.VENDOR) {
    filters.vendorId = req.user.uid;
  } else {
    filters.customerId = req.user.uid;
  }

  const orders = await OrderModel.findAll(filters);
  const { items, pagination } = paginateArray(orders, page, limit);

  return buildSuccessResponse(res, {
    message: 'Orders fetched successfully',
    data: items,
    meta: { pagination },
  });
});

/**
 * GET /api/orders/:id
 */
const getOrderById = asyncHandler(async (req, res) => {
  const order = await OrderModel.findById(req.params.id);
  if (!order) {
    throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
  }

  const isAllowed =
    req.user.role === ROLES.ADMIN ||
    order.customerId === req.user.uid ||
    order.vendorId === req.user.uid;

  if (!isAllowed) {
    throw new AppError('You are not authorized to view this order', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  return buildSuccessResponse(res, {
    message: 'Order fetched successfully',
    data: order,
  });
});

/**
 * PATCH /api/orders/:id/status
 */
const updateOrderStatus = asyncHandler(async (req, res) => {
  const { status, reason } = req.body;
  const order = await OrderModel.findById(req.params.id);

  if (!order) {
    throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
  }

  const isVendorOwner = order.vendorId === req.user.uid;
  const isAdmin = req.user.role === ROLES.ADMIN;

  if (!isVendorOwner && !isAdmin) {
    throw new AppError('Only the vendor or admin can update order status', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  if (status !== ORDER_STATUS.PENDING) {
    vendorRelayService.clearOrderTimer(order.id);
  }

  const updatedOrder = await OrderModel.updateStatusWithStockHandling(order.id, status, { reason });
  await notificationService.notifyOrderStatusUpdate({ order: updatedOrder, status });

  return buildSuccessResponse(res, {
    message: `Order status updated to '${status}'`,
    data: updatedOrder,
  });
});

/**
 * POST /api/orders/:id/cancel
 */
const cancelOrder = asyncHandler(async (req, res) => {
  const { reason } = req.body;
  const order = await OrderModel.findById(req.params.id);

  if (!order) {
    throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
  }

  const isCustomer = order.customerId === req.user.uid;
  const isVendor = order.vendorId === req.user.uid;
  const isAdmin = req.user.role === ROLES.ADMIN;

  if (!isCustomer && !isVendor && !isAdmin) {
    throw new AppError('Not authorized to cancel this order', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  if (
    isCustomer &&
    !isAdmin &&
    ![ORDER_STATUS.PENDING, ORDER_STATUS.CONFIRMED].includes(order.status)
  ) {
    throw new AppError(
      'Customers can only cancel orders while pending or confirmed',
      HTTP_STATUS.BAD_REQUEST,
      'CANNOT_CANCEL_ORDER'
    );
  }

  vendorRelayService.clearOrderTimer(order.id);

  const cancelledOrder = await OrderModel.updateStatusWithStockHandling(
    order.id,
    ORDER_STATUS.CANCELLED,
    { reason: reason || 'Cancelled by user' }
  );

  await notificationService.notifyOrderStatusUpdate({
    order: cancelledOrder,
    status: ORDER_STATUS.CANCELLED,
  });

  return buildSuccessResponse(res, {
    message: 'Order cancelled successfully',
    data: cancelledOrder,
  });
});

/**
 * GET /api/orders/:id/relay-logs
 */
const getOrderRelayLogs = asyncHandler(async (req, res) => {
  const order = await OrderModel.findById(req.params.id);
  if (!order) {
    throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
  }

  if (req.user.role !== ROLES.ADMIN && order.vendorId !== req.user.uid) {
    throw new AppError('Not authorized to view relay logs', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  const logs = await vendorRelayService.getRelayLogs(order.id);
  return buildSuccessResponse(res, {
    message: 'Order relay logs fetched',
    data: {
      orderId: order.id,
      relayStatus: order.relayStatus,
      relayHistory: order.relayHistory,
      logs,
    },
  });
});

/**
 * GET /api/orders/relay/whatsapp/webhook
 */
const verifyWhatsAppWebhook = (req, res) => {
  const result = whatsappService.verifyChallenge(req.query);
  if (result.verified) {
    return res.status(HTTP_STATUS.OK).send(result.challenge);
  }
  return res.status(HTTP_STATUS.FORBIDDEN).json({
    success: false,
    message: 'WhatsApp webhook verification failed',
  });
};

/**
 * POST /api/orders/relay/whatsapp/webhook
 */
const handleWhatsAppWebhook = asyncHandler(async (req, res) => {
  const events = whatsappService.parseWebhookPayload(req.body);
  const results = [];

  for (const event of events) {
    if (event.decision) {
      const outcome = await vendorRelayService.handleVendorRelayResponse({
        orderId: event.orderId,
        vendorPhone: event.senderPhone,
        decision: event.decision,
        channel: 'whatsapp',
        rawResponse: event.rawReply,
      });
      results.push({ messageId: event.messageId, ...outcome });
    }
  }

  return buildSuccessResponse(res, {
    message: 'WhatsApp webhook processed',
    data: { processedCount: results.length, results },
  });
});

/**
 * POST /api/orders/relay/twilio/gather
 */
const handleTwilioGatherWebhook = asyncHandler(async (req, res) => {
  const orderId = req.query.orderId || req.body.orderId;
  const digit = req.body.Digits;
  const decision = digit === '1' ? 'accept' : digit === '2' ? 'reject' : null;

  let orderNumber = '';
  if (decision && orderId) {
    const result = await vendorRelayService.handleVendorRelayResponse({
      orderId,
      decision,
      channel: 'twilio_voice',
      rawResponse: `DTMF:${digit}`,
    });
    orderNumber = result?.order?.orderNumber || '';
  }

  const twiml = twilioService.generateGatherResponseTwiml({ digit, orderNumber });
  res.set('Content-Type', 'text/xml');
  return res.status(HTTP_STATUS.OK).send(twiml);
});

/**
 * POST /api/orders/relay/twilio/status
 */
const handleTwilioStatusWebhook = asyncHandler(async (req, res) => {
  const orderId = req.query.orderId || req.body.orderId;
  const callSid = req.body.CallSid;
  const callStatus = req.body.CallStatus;

  const outcome = await vendorRelayService.handleTwilioCallStatus({
    orderId,
    callSid,
    callStatus,
  });

  return buildSuccessResponse(res, {
    message: 'Twilio call status processed',
    data: outcome,
  });
});

module.exports = {
  createOrder,
  listOrders,
  getOrderById,
  updateOrderStatus,
  cancelOrder,
  getOrderRelayLogs,
  verifyWhatsAppWebhook,
  handleWhatsAppWebhook,
  handleTwilioGatherWebhook,
  handleTwilioStatusWebhook,
};
