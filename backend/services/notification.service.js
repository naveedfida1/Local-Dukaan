const { v4: uuidv4 } = require('uuid');
const { admin, db, FieldValue, isFirebaseConfigured } = require('../config/firebase');
const { COLLECTIONS, ORDER_STATUS, ROLES } = require('../utils/constants');
const { sanitizeObject, serializeDoc } = require('../utils/helpers');

const notificationsCollection = () => db.collection(COLLECTIONS.NOTIFICATIONS);

const stringifyDataPayload = (data = {}) => {
  const out = {};
  for (const [k, v] of Object.entries(data || {})) {
    if (v !== undefined && v !== null) {
      out[k] = typeof v === 'string' ? v : JSON.stringify(v);
    }
  }
  return out;
};

const saveNotification = async ({ userId, title, body, type = 'general', data = {} }) => {
  if (!userId) return null;
  const id = uuidv4();
  const docData = sanitizeObject({
    id,
    userId,
    title,
    body,
    type,
    data,
    isRead: false,
    createdAt: FieldValue.serverTimestamp(),
  });

  await notificationsCollection().doc(id).set(docData);
  return { id, userId, title, body, type, data, isRead: false };
};

const getUserNotifications = async (userId) => {
  const snap = await notificationsCollection().where('userId', '==', userId).get();
  const notifications = snap.docs.map(serializeDoc);
  return notifications.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const clearStaleToken = async (token) => {
  try {
    const [usersSnap, vendorsSnap] = await Promise.all([
      db.collection(COLLECTIONS.USERS).where('fcmToken', '==', token).get(),
      db.collection(COLLECTIONS.VENDORS).where('fcmToken', '==', token).get(),
    ]);

    const batch = db.batch();
    let count = 0;
    usersSnap.docs.forEach((doc) => {
      batch.update(doc.ref, { fcmToken: null });
      count += 1;
    });
    vendorsSnap.docs.forEach((doc) => {
      batch.update(doc.ref, { fcmToken: null });
      count += 1;
    });
    if (count > 0) await batch.commit();
  } catch (_err) {
    // Non-fatal cleanup
  }
};

const sendPushToToken = async ({ token, title, body, data = {} }) => {
  if (!token) {
    return { sent: false, reason: 'NO_FCM_TOKEN' };
  }

  if (!isFirebaseConfigured) {
    console.info(`[FCM Sandbox] Push to token ${token.slice(0, 12)}...: ${title} - ${body}`);
    return { sent: true, simulated: true, messageId: `sim_fcm_${uuidv4()}` };
  }

  try {
    const messageId = await admin.messaging().send({
      token,
      notification: { title, body },
      data: stringifyDataPayload(data),
      android: {
        priority: 'high',
        notification: { channelId: 'localdukan_orders', sound: 'default' },
      },
      apns: {
        payload: { aps: { sound: 'default', badge: 1 } },
      },
    });
    return { sent: true, simulated: false, messageId };
  } catch (err) {
    const code = err.code || '';
    if (
      code === 'messaging/registration-token-not-registered' ||
      code === 'messaging/invalid-registration-token'
    ) {
      await clearStaleToken(token);
    }
    console.warn(`[FCM] Push delivery failed: ${err.message}`);
    return { sent: false, error: err.message, code };
  }
};

const sendPushToUser = async ({
  userId,
  collection = COLLECTIONS.USERS,
  title,
  body,
  type = 'general',
  data = {},
}) => {
  await saveNotification({ userId, title, body, type, data });

  const docSnap = await db.collection(collection).doc(userId).get();
  if (!docSnap.exists) {
    return { sent: false, reason: 'USER_NOT_FOUND' };
  }

  const fcmToken = docSnap.data()?.fcmToken;
  if (!fcmToken) {
    return { sent: false, saved: true, reason: 'NO_FCM_TOKEN' };
  }

  const pushResult = await sendPushToToken({ token: fcmToken, title, body, data });
  return { ...pushResult, saved: true };
};

const sendMulticast = async ({ tokens = [], title, body, data = {} }) => {
  const validTokens = [...new Set(tokens.filter(Boolean))];
  if (validTokens.length === 0) {
    return { successCount: 0, failureCount: 0 };
  }

  if (!isFirebaseConfigured) {
    console.info(`[FCM Sandbox] Multicast (${validTokens.length}): ${title} - ${body}`);
    return { successCount: validTokens.length, failureCount: 0, simulated: true };
  }

  try {
    const response = await admin.messaging().sendEachForMulticast({
      tokens: validTokens,
      notification: { title, body },
      data: stringifyDataPayload(data),
    });
    return {
      successCount: response.successCount,
      failureCount: response.failureCount,
    };
  } catch (err) {
    console.warn(`[FCM] Multicast error: ${err.message}`);
    return { successCount: 0, failureCount: validTokens.length, error: err.message };
  }
};

const notifyOrderCreated = async ({ order, vendor }) => {
  const title = `New Order ${order.orderNumber}`;
  const body = `You received a new order worth Rs. ${order.totalAmount} from ${
    order.customerName || 'a customer'
  }.`;

  return sendPushToUser({
    userId: vendor.uid,
    collection: COLLECTIONS.VENDORS,
    title,
    body,
    type: 'order_created',
    data: {
      orderId: order.id,
      orderNumber: order.orderNumber,
      status: order.status,
    },
  });
};

const ORDER_STATUS_MESSAGES = {
  [ORDER_STATUS.CONFIRMED]: {
    title: 'Order Confirmed',
    body: (o) => `Your order ${o.orderNumber} has been accepted by ${o.vendorName || 'the vendor'}.`,
  },
  [ORDER_STATUS.PREPARING]: {
    title: 'Order Being Prepared',
    body: (o) => `${o.vendorName || 'The vendor'} is preparing your order ${o.orderNumber}.`,
  },
  [ORDER_STATUS.READY]: {
    title: 'Order Ready',
    body: (o) => `Your order ${o.orderNumber} is packed and ready for dispatch.`,
  },
  [ORDER_STATUS.OUT_FOR_DELIVERY]: {
    title: 'Out for Delivery',
    body: (o) => `Your order ${o.orderNumber} is on the way to ${o.deliveryAddress}.`,
  },
  [ORDER_STATUS.DELIVERED]: {
    title: 'Order Delivered',
    body: (o) => `Your order ${o.orderNumber} has been delivered. Rate your experience!`,
  },
  [ORDER_STATUS.CANCELLED]: {
    title: 'Order Cancelled',
    body: (o) => `Your order ${o.orderNumber} has been cancelled.`,
  },
  [ORDER_STATUS.REJECTED]: {
    title: 'Order Rejected',
    body: (o) => `Sorry, ${o.vendorName || 'the vendor'} could not fulfill order ${o.orderNumber}.`,
  },
};

const notifyOrderStatusUpdate = async ({ order, status }) => {
  const template = ORDER_STATUS_MESSAGES[status] || {
    title: 'Order Updated',
    body: (o) => `Order ${o.orderNumber} status updated to ${status}.`,
  };

  return sendPushToUser({
    userId: order.customerId,
    collection: COLLECTIONS.USERS,
    title: template.title,
    body: template.body(order),
    type: 'order_status_updated',
    data: {
      orderId: order.id,
      orderNumber: order.orderNumber,
      status,
    },
  });
};

const notifyAdmins = async ({ title, body, type = 'admin_alert', data = {} }) => {
  const adminSnap = await db.collection(COLLECTIONS.USERS).where('role', '==', ROLES.ADMIN).get();
  const tokens = [];

  await Promise.all(
    adminSnap.docs.map(async (doc) => {
      const adminData = doc.data();
      if (adminData?.fcmToken) tokens.push(adminData.fcmToken);
      await saveNotification({
        userId: doc.id,
        title,
        body,
        type,
        data,
      });
    })
  );

  const multicastResult = await sendMulticast({ tokens, title, body, data });
  return {
    adminCount: adminSnap.size,
    ...multicastResult,
  };
};

module.exports = {
  saveNotification,
  getUserNotifications,
  sendPushToToken,
  sendPushToUser,
  sendMulticast,
  notifyOrderCreated,
  notifyOrderStatusUpdate,
  notifyAdmins,
};
