const { v4: uuidv4 } = require('uuid');
const { db, FieldValue } = require('../config/firebase');
const { env } = require('../config/env');
const {
  COLLECTIONS,
  ORDER_STATUS,
  RELAY_STATUS,
  VENDOR_MODELS,
} = require('../utils/constants');
const { sanitizeObject, serializeDoc } = require('../utils/helpers');
const OrderModel = require('../models/Order');
const VendorModel = require('../models/Vendor');
const whatsappService = require('./whatsapp.service');
const twilioService = require('./twilio.service');
const notificationService = require('./notification.service');

// Active timers keyed by orderId for 5-minute WhatsApp wait & Twilio call escalation
const activeTimers = new Map();

const relayLogsCollection = () => db.collection(COLLECTIONS.RELAY_LOGS);
const adminAlertsCollection = () => db.collection(COLLECTIONS.ADMIN_ALERTS);

const clearOrderTimer = (orderId) => {
  const existing = activeTimers.get(orderId);
  if (existing && existing.timer) {
    clearTimeout(existing.timer);
  }
  activeTimers.delete(orderId);
};

const logRelayEvent = async ({
  orderId,
  orderNumber = '',
  vendorId,
  channel,
  status,
  message = '',
  metadata = {},
}) => {
  const id = uuidv4();
  const entry = sanitizeObject({
    id,
    orderId,
    orderNumber,
    vendorId,
    channel,
    status,
    message,
    metadata,
    createdAt: FieldValue.serverTimestamp(),
  });

  await relayLogsCollection().doc(id).set(entry);
  return {
    id,
    orderId,
    channel,
    status,
    message,
    timestamp: new Date().toISOString(),
  };
};

const appendOrderRelayHistory = async (orderId, { relayStatus, channel, message, metadata = {} }) => {
  const orderRef = db.collection(COLLECTIONS.ORDERS).doc(orderId);
  const event = sanitizeObject({
    relayStatus,
    channel,
    message,
    metadata,
    timestamp: new Date().toISOString(),
  });

  await orderRef.update({
    relayStatus,
    relayHistory: FieldValue.arrayUnion(event),
    updatedAt: FieldValue.serverTimestamp(),
  });

  return event;
};

/**
 * Step 3 of Zero-Tech Relay: Alert admins when vendor neither replied on WhatsApp nor answered Twilio call.
 */
const alertAdmin = async (orderId, reason = 'Vendor did not respond to WhatsApp or Voice Call') => {
  clearOrderTimer(orderId);

  const order = await OrderModel.findById(orderId);
  if (!order || order.status !== ORDER_STATUS.PENDING) {
    return null;
  }

  const vendor = await VendorModel.findById(order.vendorId);
  const alertId = uuidv4();
  const alertMessage = `Managed vendor "${order.vendorName}" (${order.vendorPhone}) did not confirm Order ${order.orderNumber} (Rs. ${order.totalAmount}). Reason: ${reason}`;

  const alertData = sanitizeObject({
    id: alertId,
    type: 'vendor_relay_timeout',
    severity: 'high',
    orderId: order.id,
    orderNumber: order.orderNumber,
    vendorId: order.vendorId,
    vendorName: order.vendorName,
    vendorPhone: order.vendorPhone,
    totalAmount: order.totalAmount,
    message: alertMessage,
    reason,
    resolved: false,
    resolvedBy: null,
    resolvedAt: null,
    createdAt: FieldValue.serverTimestamp(),
  });

  await adminAlertsCollection().doc(alertId).set(alertData);

  await appendOrderRelayHistory(orderId, {
    relayStatus: RELAY_STATUS.ADMIN_ALERTED,
    channel: 'admin_alert',
    message: alertMessage,
    metadata: { alertId, reason },
  });

  await logRelayEvent({
    orderId,
    orderNumber: order.orderNumber,
    vendorId: order.vendorId,
    channel: 'admin_alert',
    status: RELAY_STATUS.ADMIN_ALERTED,
    message: alertMessage,
    metadata: { alertId, reason, shopName: vendor?.shopName },
  });

  await notificationService.notifyAdmins({
    title: `Action Required: Order ${order.orderNumber}`,
    body: alertMessage,
    type: 'vendor_relay_alert',
    data: {
      alertId,
      orderId: order.id,
      orderNumber: order.orderNumber,
      vendorId: order.vendorId,
    },
  });

  if (env.ADMIN_ALERT_PHONE) {
    try {
      await whatsappService.sendTextMessage({
        to: env.ADMIN_ALERT_PHONE,
        message: `[LocalDukan Admin Alert] ${alertMessage}`,
      });
    } catch (_err) {
      // Non-blocking fallback notification
    }
  }

  return { alertId, orderId, reason };
};

/**
 * Step 2 of Zero-Tech Relay: Initiate Twilio voice call after 5-minute WhatsApp wait expires.
 */
const escalateToVoiceCall = async (orderId, reason = 'No WhatsApp response within timeout') => {
  clearOrderTimer(orderId);

  const order = await OrderModel.findById(orderId);
  if (!order || order.status !== ORDER_STATUS.PENDING) {
    return null;
  }

  const vendor = await VendorModel.findById(order.vendorId);
  if (!vendor) {
    return alertAdmin(orderId, 'Vendor record missing during relay escalation');
  }

  await appendOrderRelayHistory(orderId, {
    relayStatus: RELAY_STATUS.CALL_INITIATED,
    channel: 'twilio_voice',
    message: `Initiating automated voice call to ${vendor.phone} (${reason})`,
  });

  const callResult = await twilioService.makeOrderRelayCall({
    to: vendor.phone,
    order,
    vendor,
  });

  await logRelayEvent({
    orderId,
    orderNumber: order.orderNumber,
    vendorId: vendor.uid,
    channel: 'twilio_voice',
    status: callResult.success ? RELAY_STATUS.CALL_INITIATED : RELAY_STATUS.FAILED,
    message: callResult.success
      ? `Voice call initiated (SID: ${callResult.callSid})`
      : `Voice call failed: ${callResult.error}`,
    metadata: {
      callSid: callResult.callSid || null,
      simulated: Boolean(callResult.simulated),
      reason,
    },
  });

  if (!callResult.success) {
    return alertAdmin(orderId, `Twilio voice call failed: ${callResult.error}`);
  }

  // Allow up to 90 seconds for vendor to answer and press 1/2 before escalating to admin
  const callWaitMs = Math.min(90000, env.RELAY_WAIT_TIMEOUT_MS);
  const timer = setTimeout(() => {
    alertAdmin(orderId, 'No response after automated Twilio voice call').catch((err) => {
      console.error(`[VendorRelay] Admin alert error for order ${orderId}:`, err.message);
    });
  }, callWaitMs);

  if (typeof timer.unref === 'function') timer.unref();
  activeTimers.set(orderId, { timer, stage: 'awaiting_call_response' });

  return callResult;
};

/**
 * Step 1 of Zero-Tech Relay: WhatsApp -> 5min wait -> Twilio call -> admin alert.
 */
const triggerOrderRelay = async (order, vendor) => {
  if (!order || !vendor) return null;
  if (vendor.vendorModel !== VENDOR_MODELS.MANAGED) {
    return { triggered: false, reason: 'Vendor is self-service' };
  }

  clearOrderTimer(order.id);

  const waResult = await whatsappService.sendOrderRelayMessage({ vendor, order });

  await logRelayEvent({
    orderId: order.id,
    orderNumber: order.orderNumber,
    vendorId: vendor.uid,
    channel: 'whatsapp',
    status: waResult.success ? RELAY_STATUS.WHATSAPP_SENT : RELAY_STATUS.FAILED,
    message: waResult.success
      ? `WhatsApp relay sent to ${vendor.phone} (msgId: ${waResult.messageId})`
      : `WhatsApp relay failed: ${waResult.error}`,
    metadata: {
      messageId: waResult.messageId || null,
      simulated: Boolean(waResult.simulated),
    },
  });

  // If live WhatsApp delivery outright errored, immediately fall back to Twilio voice call
  if (!waResult.success) {
    return escalateToVoiceCall(order.id, `WhatsApp delivery failed: ${waResult.error}`);
  }

  await appendOrderRelayHistory(order.id, {
    relayStatus: RELAY_STATUS.AWAITING_RESPONSE,
    channel: 'whatsapp',
    message: `WhatsApp sent; waiting ${Math.round(env.RELAY_WAIT_TIMEOUT_MS / 1000)}s for vendor reply`,
    metadata: { messageId: waResult.messageId || null },
  });

  const timer = setTimeout(() => {
    escalateToVoiceCall(order.id, 'Vendor did not respond on WhatsApp within 5 minutes').catch(
      (err) => {
        console.error(`[VendorRelay] Voice escalation error for order ${order.id}:`, err.message);
      }
    );
  }, env.RELAY_WAIT_TIMEOUT_MS);

  if (typeof timer.unref === 'function') timer.unref();
  activeTimers.set(order.id, { timer, stage: 'awaiting_whatsapp_response' });

  return {
    triggered: true,
    stage: RELAY_STATUS.AWAITING_RESPONSE,
    waitTimeoutMs: env.RELAY_WAIT_TIMEOUT_MS,
    whatsapp: waResult,
  };
};

/**
 * Processes an accept/reject response received from WhatsApp, Twilio DTMF, or Admin override.
 */
const handleVendorRelayResponse = async ({
  orderId,
  vendorPhone,
  decision,
  channel = 'whatsapp',
  rawResponse = '',
  reason = null,
}) => {
  if (!['accept', 'reject'].includes(decision)) {
    return { handled: false, reason: 'Unrecognized vendor decision' };
  }

  let order = orderId ? await OrderModel.findById(orderId) : null;
  if (!order && vendorPhone) {
    order = await OrderModel.findLatestPendingForVendorPhone(vendorPhone);
  }

  if (!order) {
    return { handled: false, reason: 'No matching pending order found' };
  }

  clearOrderTimer(order.id);

  if (order.status !== ORDER_STATUS.PENDING) {
    return {
      handled: false,
      orderId: order.id,
      reason: `Order is already in '${order.status}' state`,
    };
  }

  const targetStatus = decision === 'accept' ? ORDER_STATUS.CONFIRMED : ORDER_STATUS.REJECTED;
  const targetRelayStatus = decision === 'accept' ? RELAY_STATUS.CONFIRMED : RELAY_STATUS.REJECTED;

  const updatedOrder = await OrderModel.updateStatusWithStockHandling(order.id, targetStatus, {
    reason:
      decision === 'reject'
        ? reason || `Rejected by vendor via ${channel}`
        : undefined,
    relayUpdate: {
      relayStatus: targetRelayStatus,
      event: {
        relayStatus: targetRelayStatus,
        channel,
        message: `Vendor ${decision}ed order via ${channel}`,
        metadata: { rawResponse },
        timestamp: new Date().toISOString(),
      },
    },
  });

  await logRelayEvent({
    orderId: order.id,
    orderNumber: order.orderNumber,
    vendorId: order.vendorId,
    channel,
    status: targetRelayStatus,
    message: `Order ${targetStatus} via ${channel}`,
    metadata: { rawResponse },
  });

  // Resolve any open admin alerts for this order
  const openAlerts = await adminAlertsCollection()
    .where('orderId', '==', order.id)
    .where('resolved', '==', false)
    .get();

  if (!openAlerts.empty) {
    const batch = db.batch();
    openAlerts.docs.forEach((doc) => {
      batch.update(doc.ref, {
        resolved: true,
        resolvedAt: FieldValue.serverTimestamp(),
        resolutionNote: `Order ${targetStatus} via ${channel}`,
      });
    });
    await batch.commit();
  }

  await notificationService.notifyOrderStatusUpdate({
    order: updatedOrder,
    status: targetStatus,
  });

  // Send quick confirmation message back on WhatsApp if vendor replied via WhatsApp
  if (channel === 'whatsapp' && order.vendorPhone) {
    whatsappService
      .sendTextMessage({
        to: order.vendorPhone,
        message: `Shukriya! Order ${order.orderNumber} ${
          decision === 'accept' ? 'confirm ho gaya hai' : 'reject kar diya gaya hai'
        }.`,
      })
      .catch(() => {});
  }

  return {
    handled: true,
    order: updatedOrder,
    decision,
    channel,
  };
};

const handleTwilioCallStatus = async ({ orderId, callSid, callStatus }) => {
  if (!orderId) return null;

  await logRelayEvent({
    orderId,
    vendorId: '',
    channel: 'twilio_voice',
    status: `call_${callStatus}`,
    message: `Twilio call ${callSid} reported status: ${callStatus}`,
    metadata: { callSid, callStatus },
  });

  const failedStatuses = ['no-answer', 'busy', 'failed', 'canceled'];
  if (failedStatuses.includes(String(callStatus).toLowerCase())) {
    const order = await OrderModel.findById(orderId);
    if (order && order.status === ORDER_STATUS.PENDING) {
      return alertAdmin(orderId, `Vendor call ${callStatus}`);
    }
  }

  return { orderId, callSid, callStatus };
};

const getRelayLogs = async (orderId) => {
  const snap = await relayLogsCollection().where('orderId', '==', orderId).get();
  const logs = snap.docs.map(serializeDoc);
  return logs.sort((a, b) => new Date(a.createdAt || 0) - new Date(b.createdAt || 0));
};

const getAdminAlerts = async ({ resolved } = {}) => {
  let query = adminAlertsCollection();
  if (resolved !== undefined) {
    query = query.where('resolved', '==', resolved === true || resolved === 'true');
  }
  const snap = await query.get();
  const alerts = snap.docs.map(serializeDoc);
  return alerts.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const resolveAdminAlert = async (alertId, adminUid, notes = '') => {
  const docRef = adminAlertsCollection().doc(alertId);
  const snap = await docRef.get();
  if (!snap.exists) return null;

  await docRef.update({
    resolved: true,
    resolvedBy: adminUid,
    resolutionNote: notes || 'Resolved by admin',
    resolvedAt: FieldValue.serverTimestamp(),
  });

  const updated = await docRef.get();
  return serializeDoc(updated);
};

module.exports = {
  triggerOrderRelay,
  escalateToVoiceCall,
  alertAdmin,
  handleVendorRelayResponse,
  handleTwilioCallStatus,
  clearOrderTimer,
  getRelayLogs,
  getAdminAlerts,
  resolveAdminAlert,
  _activeTimers: activeTimers,
};
