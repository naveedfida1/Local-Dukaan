const crypto = require('crypto');
const axios = require('axios');
const { v4: uuidv4 } = require('uuid');
const { db, FieldValue } = require('../config/firebase');
const { env, isPlaceholder } = require('../config/env');
const {
  COLLECTIONS,
  HTTP_STATUS,
  PAYMENT_METHODS,
  PAYMENT_STATUS,
} = require('../utils/constants');
const { normalizePhoneNumber, roundCurrency, sanitizeObject, serializeDoc } = require('../utils/helpers');
const { AppError } = require('../middleware/errorHandler');

const paymentsCollection = () => db.collection(COLLECTIONS.PAYMENTS);

const isJazzCashConfigured = () =>
  !isPlaceholder(env.JAZZCASH_MERCHANT_ID) &&
  !isPlaceholder(env.JAZZCASH_PASSWORD) &&
  !isPlaceholder(env.JAZZCASH_SALT);

const isEasyPaisaConfigured = () =>
  !isPlaceholder(env.EASYPAISA_STORE_ID) && !isPlaceholder(env.EASYPAISA_TOKEN);

const formatJazzCashDate = (date = new Date()) => {
  const pad = (n) => String(n).padStart(2, '0');
  return (
    `${date.getFullYear()}${pad(date.getMonth() + 1)}${pad(date.getDate())}` +
    `${pad(date.getHours())}${pad(date.getMinutes())}${pad(date.getSeconds())}`
  );
};

const toLocalMobile = (phone) => {
  const normalized = normalizePhoneNumber(phone);
  if (normalized.startsWith('+92')) {
    return `0${normalized.slice(3)}`;
  }
  return normalized.replace(/^\+/, '');
};

/**
 * Generates JazzCash HMAC-SHA256 pp_SecureHash per JazzCash Merchant API specification.
 */
const generateJazzCashSecureHash = (params = {}, salt = env.JAZZCASH_SALT) => {
  const sortedKeys = Object.keys(params)
    .filter((k) => k !== 'pp_SecureHash' && params[k] !== undefined && params[k] !== null && params[k] !== '')
    .sort();

  const hashString = [salt, ...sortedKeys.map((k) => String(params[k]))].join('&');
  return crypto.createHmac('sha256', String(salt)).update(hashString).digest('hex').toUpperCase();
};

const createPaymentRecord = async (record) => {
  const id = record.id || uuidv4();
  const data = sanitizeObject({
    ...record,
    id,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  await paymentsCollection().doc(id).set(data);
  const snap = await paymentsCollection().doc(id).get();
  return serializeDoc(snap);
};

const updateOrderPaymentState = async ({ orderId, paymentStatus, transactionId }) => {
  const orderRef = db.collection(COLLECTIONS.ORDERS).doc(orderId);
  await orderRef.update(
    sanitizeObject({
      paymentStatus,
      ...(transactionId ? { paymentTransactionId: transactionId } : {}),
      updatedAt: FieldValue.serverTimestamp(),
    })
  );
};

const initiateCODPayment = async ({ order }) => {
  const txnRef = `COD-${order.orderNumber}`;
  const payment = await createPaymentRecord({
    orderId: order.id,
    orderNumber: order.orderNumber,
    customerId: order.customerId,
    vendorId: order.vendorId,
    amount: roundCurrency(order.totalAmount),
    currency: 'PKR',
    paymentMethod: PAYMENT_METHODS.COD,
    status: PAYMENT_STATUS.COD_PENDING,
    transactionRef: txnRef,
    gatewayMode: 'cash_on_delivery',
  });

  await updateOrderPaymentState({
    orderId: order.id,
    paymentStatus: PAYMENT_STATUS.COD_PENDING,
    transactionId: payment.id,
  });

  return {
    payment,
    gatewayResponse: {
      method: PAYMENT_METHODS.COD,
      message: 'Cash on Delivery selected. Pay rider upon delivery.',
    },
  };
};

const initiateJazzCashPayment = async ({
  order,
  customerPhone,
  cnicLast6 = '345678',
}) => {
  const now = new Date();
  const expiry = new Date(now.getTime() + 60 * 60 * 1000);
  const txnRef = `T${formatJazzCashDate(now)}${Math.floor(100 + Math.random() * 900)}`;
  const amountInPaisa = Math.round(roundCurrency(order.totalAmount) * 100);
  const mobile = toLocalMobile(customerPhone || order.customerPhone);

  const payload = {
    pp_Version: '2.0',
    pp_TxnType: 'MWALLET',
    pp_Language: 'EN',
    pp_MerchantID: env.JAZZCASH_MERCHANT_ID || 'SANDBOX_MERCHANT',
    pp_Password: env.JAZZCASH_PASSWORD || 'SANDBOX_PASSWORD',
    pp_TxnRefNo: txnRef,
    pp_Amount: String(amountInPaisa),
    pp_TxnCurrency: 'PKR',
    pp_TxnDateTime: formatJazzCashDate(now),
    pp_BillReference: order.orderNumber,
    pp_Description: `LocalDukan Order ${order.orderNumber}`,
    pp_TxnExpiryDateTime: formatJazzCashDate(expiry),
    pp_ReturnURL: env.JAZZCASH_RETURN_URL || 'https://api.localdukan.pk/api/payments/jazzcash/callback',
    pp_MobileNumber: mobile,
    pp_CNIC: String(cnicLast6 || '345678'),
  };

  payload.pp_SecureHash = generateJazzCashSecureHash(payload, env.JAZZCASH_SALT || 'sandbox-salt');

  const payment = await createPaymentRecord({
    orderId: order.id,
    orderNumber: order.orderNumber,
    customerId: order.customerId,
    vendorId: order.vendorId,
    amount: roundCurrency(order.totalAmount),
    currency: 'PKR',
    paymentMethod: PAYMENT_METHODS.JAZZCASH,
    status: PAYMENT_STATUS.PENDING,
    transactionRef: txnRef,
    gatewayMode: isJazzCashConfigured() ? 'live' : 'sandbox',
    requestMetadata: {
      pp_TxnRefNo: txnRef,
      pp_BillReference: order.orderNumber,
      pp_MobileNumber: mobile,
    },
  });

  await updateOrderPaymentState({
    orderId: order.id,
    paymentStatus: PAYMENT_STATUS.PENDING,
    transactionId: payment.id,
  });

  if (!isJazzCashConfigured()) {
    return {
      payment,
      gatewayResponse: {
        mode: 'sandbox',
        txnRef,
        message: 'JazzCash sandbox transaction initialized. Confirm via /api/payments/jazzcash/callback.',
        callbackPayloadSample: {
          pp_TxnRefNo: txnRef,
          pp_BillReference: order.orderNumber,
          pp_ResponseCode: '000',
          pp_ResponseMessage: 'Thank you for Using JazzCash (Sandbox)',
          pp_Amount: String(amountInPaisa),
        },
      },
    };
  }

  const response = await axios.post(env.JAZZCASH_API_URL, payload, {
    headers: { 'Content-Type': 'application/json' },
    timeout: 20000,
  });

  const gwData = response.data || {};
  const isSuccess = gwData.pp_ResponseCode === '000';

  if (isSuccess) {
    await paymentsCollection().doc(payment.id).update({
      status: PAYMENT_STATUS.PAID,
      gatewayResponse: gwData,
      updatedAt: FieldValue.serverTimestamp(),
    });
    await updateOrderPaymentState({
      orderId: order.id,
      paymentStatus: PAYMENT_STATUS.PAID,
      transactionId: payment.id,
    });
  }

  return {
    payment: serializeDoc(await paymentsCollection().doc(payment.id).get()),
    gatewayResponse: gwData,
  };
};

const verifyJazzCashCallback = async (payload = {}) => {
  const txnRef = payload.pp_TxnRefNo;
  if (!txnRef) {
    throw new AppError('pp_TxnRefNo is required in JazzCash callback', HTTP_STATUS.BAD_REQUEST, 'MISSING_TXN_REF');
  }

  if (isJazzCashConfigured() && payload.pp_SecureHash) {
    const expectedHash = generateJazzCashSecureHash(payload, env.JAZZCASH_SALT);
    const actualHash = String(payload.pp_SecureHash).toUpperCase();
    const expectedBuf = Buffer.from(expectedHash, 'utf8');
    const actualBuf = Buffer.from(actualHash, 'utf8');
    if (expectedBuf.length !== actualBuf.length || !crypto.timingSafeEqual(expectedBuf, actualBuf)) {
      throw new AppError('Invalid JazzCash secure hash signature', HTTP_STATUS.UNAUTHORIZED, 'INVALID_SIGNATURE');
    }
  }

  const snap = await paymentsCollection().where('transactionRef', '==', txnRef).limit(1).get();
  if (snap.empty) {
    throw new AppError(`Payment record not found for transaction ${txnRef}`, HTTP_STATUS.NOT_FOUND, 'PAYMENT_NOT_FOUND');
  }

  const paymentDoc = snap.docs[0];
  const payment = serializeDoc(paymentDoc);
  const isPaid = payload.pp_ResponseCode === '000' || payload.pp_ResponseCode === '121';
  const newStatus = isPaid ? PAYMENT_STATUS.PAID : PAYMENT_STATUS.FAILED;

  await paymentDoc.ref.update({
    status: newStatus,
    gatewayResponse: payload,
    updatedAt: FieldValue.serverTimestamp(),
  });

  await updateOrderPaymentState({
    orderId: payment.orderId,
    paymentStatus: newStatus,
    transactionId: payment.id,
  });

  return {
    verified: true,
    paid: isPaid,
    payment: serializeDoc(await paymentDoc.ref.get()),
  };
};

const initiateEasyPaisaPayment = async ({
  order,
  customerPhone,
  email,
}) => {
  const txnRef = `EP-${order.orderNumber}-${Date.now().toString().slice(-4)}`;
  const mobile = toLocalMobile(customerPhone || order.customerPhone);
  const amountStr = roundCurrency(order.totalAmount).toFixed(2);

  const payload = {
    orderId: txnRef,
    storeId: env.EASYPAISA_STORE_ID || 'SANDBOX_STORE',
    transactionAmount: amountStr,
    transactionType: 'MA',
    mobileAccountNo: mobile,
    emailAddress: email || 'customer@localdukan.pk',
    ...(env.EASYPAISA_ACCOUNT_NUM ? { accountNum: env.EASYPAISA_ACCOUNT_NUM } : {}),
  };

  const payment = await createPaymentRecord({
    orderId: order.id,
    orderNumber: order.orderNumber,
    customerId: order.customerId,
    vendorId: order.vendorId,
    amount: roundCurrency(order.totalAmount),
    currency: 'PKR',
    paymentMethod: PAYMENT_METHODS.EASYPAISA,
    status: PAYMENT_STATUS.PENDING,
    transactionRef: txnRef,
    gatewayMode: isEasyPaisaConfigured() ? 'live' : 'sandbox',
    requestMetadata: {
      orderId: txnRef,
      mobileAccountNo: mobile,
    },
  });

  await updateOrderPaymentState({
    orderId: order.id,
    paymentStatus: PAYMENT_STATUS.PENDING,
    transactionId: payment.id,
  });

  if (!isEasyPaisaConfigured()) {
    return {
      payment,
      gatewayResponse: {
        mode: 'sandbox',
        txnRef,
        message: 'EasyPaisa sandbox transaction initialized. Confirm via /api/payments/easypaisa/callback.',
        callbackPayloadSample: {
          orderId: txnRef,
          responseCode: '0000',
          transactionStatus: 'PAID',
          transactionId: `EP_SIM_${Date.now()}`,
        },
      },
    };
  }

  const credentials = Buffer.from(`${env.EASYPAISA_STORE_ID}:${env.EASYPAISA_TOKEN}`).toString('base64');
  const response = await axios.post(env.EASYPAISA_API_URL, payload, {
    headers: {
      'Content-Type': 'application/json',
      Credentials: credentials,
    },
    timeout: 20000,
  });

  const gwData = response.data || {};
  const isSuccess = gwData.responseCode === '0000' || gwData.transactionStatus === 'PAID';

  if (isSuccess) {
    await paymentsCollection().doc(payment.id).update({
      status: PAYMENT_STATUS.PAID,
      gatewayResponse: gwData,
      updatedAt: FieldValue.serverTimestamp(),
    });
    await updateOrderPaymentState({
      orderId: order.id,
      paymentStatus: PAYMENT_STATUS.PAID,
      transactionId: payment.id,
    });
  }

  return {
    payment: serializeDoc(await paymentsCollection().doc(payment.id).get()),
    gatewayResponse: gwData,
  };
};

const verifyEasyPaisaCallback = async (payload = {}) => {
  const txnRef = payload.orderId || payload.transactionRef || payload.orderRefNumber;
  if (!txnRef) {
    throw new AppError('orderId / transactionRef is required in EasyPaisa callback', HTTP_STATUS.BAD_REQUEST, 'MISSING_TXN_REF');
  }

  const snap = await paymentsCollection().where('transactionRef', '==', txnRef).limit(1).get();
  if (snap.empty) {
    throw new AppError(`Payment record not found for reference ${txnRef}`, HTTP_STATUS.NOT_FOUND, 'PAYMENT_NOT_FOUND');
  }

  const paymentDoc = snap.docs[0];
  const payment = serializeDoc(paymentDoc);
  const isPaid =
    payload.responseCode === '0000' ||
    String(payload.transactionStatus || payload.status || '').toUpperCase() === 'PAID';
  const newStatus = isPaid ? PAYMENT_STATUS.PAID : PAYMENT_STATUS.FAILED;

  await paymentDoc.ref.update({
    status: newStatus,
    gatewayResponse: payload,
    updatedAt: FieldValue.serverTimestamp(),
  });

  await updateOrderPaymentState({
    orderId: payment.orderId,
    paymentStatus: newStatus,
    transactionId: payment.id,
  });

  return {
    verified: true,
    paid: isPaid,
    payment: serializeDoc(await paymentDoc.ref.get()),
  };
};

const initiatePayment = async ({
  order,
  paymentMethod,
  customerPhone,
  cnicLast6,
  email,
}) => {
  const method = paymentMethod || order.paymentMethod || PAYMENT_METHODS.COD;

  if (order.paymentStatus === PAYMENT_STATUS.PAID) {
    throw new AppError('Order has already been paid', HTTP_STATUS.CONFLICT, 'ALREADY_PAID');
  }

  if (method === PAYMENT_METHODS.JAZZCASH) {
    return initiateJazzCashPayment({ order, customerPhone, cnicLast6 });
  }
  if (method === PAYMENT_METHODS.EASYPAISA) {
    return initiateEasyPaisaPayment({ order, customerPhone, email });
  }
  return initiateCODPayment({ order });
};

const getPaymentByOrderId = async (orderId) => {
  const snap = await paymentsCollection().where('orderId', '==', orderId).get();
  if (snap.empty) return [];
  const records = snap.docs.map(serializeDoc);
  return records.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const getPaymentHistory = async ({ customerId, vendorId, status } = {}) => {
  let query = paymentsCollection();
  if (customerId) query = query.where('customerId', '==', customerId);
  else if (vendorId) query = query.where('vendorId', '==', vendorId);

  const snap = await query.get();
  let records = snap.docs.map(serializeDoc);
  if (customerId && vendorId) {
    records = records.filter((p) => p.vendorId === vendorId);
  }
  if (status) {
    records = records.filter((p) => p.status === status);
  }
  return records.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const refundOrderPayment = async ({ orderId, reason = 'Admin refund', refundedBy }) => {
  const payments = await getPaymentByOrderId(orderId);
  const paidPayment = payments.find((p) => p.status === PAYMENT_STATUS.PAID);

  if (!paidPayment) {
    throw new AppError('No completed payment found to refund for this order', HTTP_STATUS.BAD_REQUEST, 'NO_PAID_PAYMENT');
  }

  await paymentsCollection().doc(paidPayment.id).update({
    status: PAYMENT_STATUS.REFUNDED,
    refundReason: reason,
    refundedBy,
    refundedAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });

  await updateOrderPaymentState({
    orderId,
    paymentStatus: PAYMENT_STATUS.REFUNDED,
    transactionId: paidPayment.id,
  });

  return serializeDoc(await paymentsCollection().doc(paidPayment.id).get());
};

module.exports = {
  isJazzCashConfigured,
  isEasyPaisaConfigured,
  generateJazzCashSecureHash,
  initiateCODPayment,
  initiateJazzCashPayment,
  verifyJazzCashCallback,
  initiateEasyPaisaPayment,
  verifyEasyPaisaCallback,
  initiatePayment,
  getPaymentByOrderId,
  getPaymentHistory,
  refundOrderPayment,
};
