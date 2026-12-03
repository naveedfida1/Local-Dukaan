const { v4: uuidv4 } = require('uuid');
const { db, FieldValue } = require('../config/firebase');
const {
  COLLECTIONS,
  HTTP_STATUS,
  ORDER_STATUS,
  ORDER_STATUS_LIST,
  ORDER_STATUS_TRANSITIONS,
  PAYMENT_METHODS,
  PAYMENT_METHOD_LIST,
  PAYMENT_STATUS,
  RELAY_STATUS,
  VENDOR_MODELS,
} = require('../utils/constants');
const {
  generateOrderNumber,
  normalizeLocation,
  roundCurrency,
  sanitizeObject,
  serializeDoc,
} = require('../utils/helpers');
const { AppError } = require('../middleware/errorHandler');

const ordersCollection = () => db.collection(COLLECTIONS.ORDERS);

const STATUS_TIMESTAMP_KEYS = Object.freeze({
  [ORDER_STATUS.PENDING]: 'placedAt',
  [ORDER_STATUS.CONFIRMED]: 'confirmedAt',
  [ORDER_STATUS.PREPARING]: 'preparingAt',
  [ORDER_STATUS.READY]: 'readyAt',
  [ORDER_STATUS.OUT_FOR_DELIVERY]: 'outForDeliveryAt',
  [ORDER_STATUS.DELIVERED]: 'deliveredAt',
  [ORDER_STATUS.CANCELLED]: 'cancelledAt',
  [ORDER_STATUS.REJECTED]: 'rejectedAt',
});

const buildOrderData = (input = {}) => {
  const id = input.id ? String(input.id).trim() : uuidv4();
  const paymentMethod = PAYMENT_METHOD_LIST.includes(input.paymentMethod)
    ? input.paymentMethod
    : PAYMENT_METHODS.COD;

  const initialPaymentStatus =
    paymentMethod === PAYMENT_METHODS.COD ? PAYMENT_STATUS.COD_PENDING : PAYMENT_STATUS.PENDING;

  const vendorModel = input.vendorModel || VENDOR_MODELS.SELF_SERVICE;
  const nowIso = new Date().toISOString();

  const items = (input.items || []).map((item) => ({
    productId: String(item.productId),
    name: String(item.name || ''),
    price: roundCurrency(item.price),
    unit: String(item.unit || 'piece'),
    quantity: Number(item.quantity || 1),
    subtotal: roundCurrency(Number(item.price || 0) * Number(item.quantity || 1)),
    image: item.image || null,
  }));

  return sanitizeObject({
    id,
    orderNumber: input.orderNumber || generateOrderNumber(),
    customerId: String(input.customerId),
    customerName: input.customerName || '',
    customerPhone: input.customerPhone || '',
    vendorId: String(input.vendorId),
    vendorName: input.vendorName || '',
    vendorPhone: input.vendorPhone || '',
    vendorModel,
    items,
    subtotal: roundCurrency(input.subtotal),
    deliveryFee: roundCurrency(input.deliveryFee || 0),
    managementFee: roundCurrency(input.managementFee || 0),
    totalAmount: roundCurrency(input.totalAmount),
    status: ORDER_STATUS.PENDING,
    paymentMethod,
    paymentStatus: input.paymentStatus || initialPaymentStatus,
    paymentTransactionId: null,
    deliveryAddress: String(input.deliveryAddress || '').trim(),
    customerLocation: normalizeLocation(input.customerLocation),
    vendorLocation: normalizeLocation(input.vendorLocation),
    notes: input.notes ? String(input.notes).trim() : '',
    relayStatus:
      vendorModel === VENDOR_MODELS.MANAGED
        ? RELAY_STATUS.WHATSAPP_SENT
        : RELAY_STATUS.NOT_REQUIRED,
    relayHistory: [],
    cancellationReason: null,
    timestamps: {
      placedAt: nowIso,
      confirmedAt: null,
      preparingAt: null,
      readyAt: null,
      outForDeliveryAt: null,
      deliveredAt: null,
      cancelledAt: null,
      rejectedAt: null,
    },
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });
};

const toOrderResponse = (docSnap) => {
  const order = serializeDoc(docSnap);
  if (!order) return null;
  return {
    id: order.id,
    orderNumber: order.orderNumber || order.id,
    customerId: order.customerId,
    customerName: order.customerName || '',
    customerPhone: order.customerPhone || '',
    vendorId: order.vendorId,
    vendorName: order.vendorName || '',
    vendorPhone: order.vendorPhone || '',
    vendorModel: order.vendorModel || VENDOR_MODELS.SELF_SERVICE,
    items: Array.isArray(order.items) ? order.items : [],
    subtotal: Number(order.subtotal || 0),
    deliveryFee: Number(order.deliveryFee || 0),
    managementFee: Number(order.managementFee || 0),
    totalAmount: Number(order.totalAmount || 0),
    status: order.status || ORDER_STATUS.PENDING,
    paymentMethod: order.paymentMethod || PAYMENT_METHODS.COD,
    paymentStatus: order.paymentStatus || PAYMENT_STATUS.PENDING,
    paymentTransactionId: order.paymentTransactionId || null,
    deliveryAddress: order.deliveryAddress || '',
    customerLocation: order.customerLocation || null,
    vendorLocation: order.vendorLocation || null,
    notes: order.notes || '',
    relayStatus: order.relayStatus || RELAY_STATUS.NOT_REQUIRED,
    relayHistory: Array.isArray(order.relayHistory) ? order.relayHistory : [],
    cancellationReason: order.cancellationReason || null,
    timestamps: order.timestamps || {},
    createdAt: order.createdAt || null,
    updatedAt: order.updatedAt || null,
  };
};

const canTransitionStatus = (currentStatus, targetStatus) => {
  if (!ORDER_STATUS_LIST.includes(targetStatus)) return false;
  const allowed = ORDER_STATUS_TRANSITIONS[currentStatus] || [];
  return allowed.includes(targetStatus);
};

const findById = async (id) => {
  if (!id) return null;
  const snap = await ordersCollection().doc(id).get();
  return toOrderResponse(snap);
};

const findLatestPendingForVendorPhone = async (vendorPhone) => {
  const snap = await ordersCollection()
    .where('vendorPhone', '==', vendorPhone)
    .where('status', '==', ORDER_STATUS.PENDING)
    .get();

  if (snap.empty) return null;
  const orders = snap.docs
    .map(toOrderResponse)
    .sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
  return orders[0] || null;
};

const findAll = async ({
  customerId,
  vendorId,
  status,
  vendorModel,
  relayStatus,
  paymentStatus,
  startDate,
  endDate,
} = {}) => {
  let query = ordersCollection();
  if (customerId) {
    query = query.where('customerId', '==', customerId);
  } else if (vendorId) {
    query = query.where('vendorId', '==', vendorId);
  } else if (status) {
    query = query.where('status', '==', status);
  }

  const snap = await query.get();
  let orders = snap.docs.map(toOrderResponse);

  if (customerId && vendorId) {
    orders = orders.filter((o) => o.vendorId === vendorId);
  }
  if (status) {
    orders = orders.filter((o) => o.status === status);
  }
  if (vendorModel) {
    orders = orders.filter((o) => o.vendorModel === vendorModel);
  }
  if (relayStatus) {
    orders = orders.filter((o) => o.relayStatus === relayStatus);
  }
  if (paymentStatus) {
    orders = orders.filter((o) => o.paymentStatus === paymentStatus);
  }
  if (startDate) {
    const startMs = new Date(startDate).getTime();
    if (!Number.isNaN(startMs)) {
      orders = orders.filter((o) => new Date(o.createdAt || 0).getTime() >= startMs);
    }
  }
  if (endDate) {
    const endMs = new Date(endDate).getTime();
    if (!Number.isNaN(endMs)) {
      orders = orders.filter((o) => new Date(o.createdAt || 0).getTime() <= endMs);
    }
  }

  return orders.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

/**
 * Updates order status and optionally restores product stock when cancelled/rejected.
 */
const updateStatusWithStockHandling = async (orderId, targetStatus, { reason, relayUpdate } = {}) => {
  const orderRef = ordersCollection().doc(orderId);

  const updatedOrder = await db.runTransaction(async (tx) => {
    const orderSnap = await tx.get(orderRef);
    if (!orderSnap.exists) {
      throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
    }

    const current = orderSnap.data();
    if (current.status === targetStatus) {
      return toOrderResponse(orderSnap);
    }

    if (!canTransitionStatus(current.status, targetStatus)) {
      throw new AppError(
        `Cannot transition order from '${current.status}' to '${targetStatus}'`,
        HTTP_STATUS.BAD_REQUEST,
        'INVALID_STATUS_TRANSITION'
      );
    }

    const shouldRestoreStock =
      targetStatus === ORDER_STATUS.CANCELLED || targetStatus === ORDER_STATUS.REJECTED;

    if (shouldRestoreStock && Array.isArray(current.items)) {
      for (const item of current.items) {
        if (!item.productId) continue;
        const productRef = db.collection(COLLECTIONS.PRODUCTS).doc(item.productId);
        const productSnap = await tx.get(productRef);
        if (productSnap.exists) {
          const pData = productSnap.data();
          const newQty = Number(pData.stockQuantity || 0) + Number(item.quantity || 0);
          tx.update(productRef, {
            stockQuantity: newQty,
            inStock: newQty > 0,
            updatedAt: FieldValue.serverTimestamp(),
          });
        }
      }
    }

    const tsKey = STATUS_TIMESTAMP_KEYS[targetStatus];
    const nowIso = new Date().toISOString();
    const updatedTimestamps = {
      ...(current.timestamps || {}),
      ...(tsKey ? { [tsKey]: nowIso } : {}),
    };

    const updates = {
      status: targetStatus,
      timestamps: updatedTimestamps,
      updatedAt: FieldValue.serverTimestamp(),
    };

    if (reason) {
      updates.cancellationReason = String(reason).trim();
    }

    if (targetStatus === ORDER_STATUS.DELIVERED && current.paymentMethod === PAYMENT_METHODS.COD) {
      updates.paymentStatus = PAYMENT_STATUS.PAID;
    }

    if (relayUpdate) {
      if (relayUpdate.relayStatus) {
        updates.relayStatus = relayUpdate.relayStatus;
      }
      if (relayUpdate.event) {
        const currentHistory = Array.isArray(current.relayHistory) ? current.relayHistory : [];
        updates.relayHistory = [...currentHistory, relayUpdate.event];
      }
    }

    tx.update(orderRef, sanitizeObject(updates));

    return {
      ...current,
      ...updates,
      id: orderSnap.id,
      createdAt: current.createdAt,
      updatedAt: nowIso,
    };
  });

  // Fetch clean serialized document after commit so FieldValue timestamps resolve accurately
  const freshSnap = await orderRef.get();
  return freshSnap.exists ? toOrderResponse(freshSnap) : updatedOrder;
};

module.exports = {
  COLLECTION: COLLECTIONS.ORDERS,
  STATUS_TIMESTAMP_KEYS,
  buildOrderData,
  toOrderResponse,
  canTransitionStatus,
  findById,
  findLatestPendingForVendorPhone,
  findAll,
  updateStatusWithStockHandling,
};
