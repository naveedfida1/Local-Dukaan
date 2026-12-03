process.env.NODE_ENV = 'test';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const { app } = require('../server');
const helpers = require('../utils/helpers');
const { ORDER_STATUS, PAYMENT_METHODS, VENDOR_MODELS } = require('../utils/constants');
const OrderModel = require('../models/Order');
const UserModel = require('../models/User');
const VendorModel = require('../models/Vendor');
const ProductModel = require('../models/Product');
const CategoryModel = require('../models/Category');
const ReviewModel = require('../models/Review');
const mapsService = require('../services/maps.service');
const whatsappService = require('../services/whatsapp.service');
const twilioService = require('../services/twilio.service');
const paymentService = require('../services/payment.service');
const vendorRelayService = require('../services/vendorRelay.service');

const makeRequest = (server, { method = 'GET', path = '/', body = null, headers = {} }) =>
  new Promise((resolve, reject) => {
    const addr = server.address();
    const payload = body ? JSON.stringify(body) : null;
    const req = http.request(
      {
        hostname: '127.0.0.1',
        port: addr.port,
        path,
        method,
        headers: {
          ...(payload ? { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(payload) } : {}),
          ...headers,
        },
      },
      (res) => {
        let raw = '';
        res.on('data', (chunk) => {
          raw += chunk;
        });
        res.on('end', () => {
          let parsed = raw;
          try {
            parsed = JSON.parse(raw);
          } catch (_err) {
            // Keep raw text (e.g. TwiML XML or webhook challenge)
          }
          resolve({ status: res.statusCode, headers: res.headers, body: parsed });
        });
      }
    );
    req.on('error', reject);
    if (payload) req.write(payload);
    req.end();
  });

test('Phone normalization and WhatsApp formatting for Pakistani numbers', () => {
  assert.equal(helpers.normalizePhoneNumber('03001234567'), '+923001234567');
  assert.equal(helpers.normalizePhoneNumber('0300-1234567'), '+923001234567');
  assert.equal(helpers.normalizePhoneNumber('923001234567'), '+923001234567');
  assert.equal(helpers.normalizePhoneNumber('00923001234567'), '+923001234567');
  assert.equal(helpers.normalizePhoneNumber('+92 300 1234567'), '+923001234567');
  assert.equal(helpers.formatPhoneForWhatsApp('03001234567'), '923001234567');
});

test('Order totals calculation handles self-service vs managed management fees', () => {
  const items = [
    { price: 120, quantity: 2 },
    { price: 50, quantity: 3 },
  ];
  const selfTotals = helpers.calculateOrderTotals({
    items,
    managementFeePercent: 5,
    deliveryFee: 60,
    vendorModel: VENDOR_MODELS.SELF_SERVICE,
  });
  assert.equal(selfTotals.subtotal, 390);
  assert.equal(selfTotals.managementFee, 0);
  assert.equal(selfTotals.deliveryFee, 60);
  assert.equal(selfTotals.totalAmount, 450);

  const managedTotals = helpers.calculateOrderTotals({
    items,
    managementFeePercent: 5,
    deliveryFee: 60,
    vendorModel: VENDOR_MODELS.MANAGED,
  });
  assert.equal(managedTotals.subtotal, 390);
  assert.equal(managedTotals.managementFee, 19.5);
  assert.equal(managedTotals.totalAmount, 469.5 - 19.5); // customer pays subtotal + deliveryFee
});

test('Haversine distance and nearby vendor discovery work accurately', () => {
  // Riphah / Township Lahore approx -> Model Town Lahore approx (~6-8 km)
  const customer = { lat: 31.4504, lng: 74.2734 };
  const closeVendor = {
    uid: 'v1',
    shopName: 'Ali Sabzi Wala',
    shopType: 'sabzi',
    isActive: true,
    isCurrentlyOpen: true,
    deliveryRadius: 5,
    rating: 4.5,
    location: { lat: 31.4604, lng: 74.2834 }, // ~1.46 km away
  };
  const farVendor = {
    uid: 'v2',
    shopName: 'Far Kiryana',
    shopType: 'kiryana',
    isActive: true,
    isCurrentlyOpen: true,
    deliveryRadius: 5,
    rating: 4.9,
    location: { lat: 31.5546, lng: 74.3572 }, // > 13 km away
  };

  const dClose = mapsService.calculateHaversineDistance(customer, closeVendor.location);
  assert.ok(dClose > 1 && dClose < 2.5);

  const nearby = mapsService.findNearbyVendors({
    lat: customer.lat,
    lng: customer.lng,
    radiusKm: 5,
    vendors: [farVendor, closeVendor],
  });
  assert.equal(nearby.length, 1);
  assert.equal(nearby[0].uid, 'v1');
  assert.equal(nearby[0].withinVendorDeliveryRadius, true);
});

test('Order status state machine enforces valid transitions', () => {
  assert.equal(OrderModel.canTransitionStatus(ORDER_STATUS.PENDING, ORDER_STATUS.CONFIRMED), true);
  assert.equal(OrderModel.canTransitionStatus(ORDER_STATUS.PENDING, ORDER_STATUS.REJECTED), true);
  assert.equal(OrderModel.canTransitionStatus(ORDER_STATUS.PENDING, ORDER_STATUS.DELIVERED), false);
  assert.equal(OrderModel.canTransitionStatus(ORDER_STATUS.DELIVERED, ORDER_STATUS.CANCELLED), false);
});

test('WhatsApp webhook parsing handles interactive buttons and Roman Urdu replies', () => {
  const challenge = whatsappService.verifyChallenge({
    'hub.mode': 'subscribe',
    'hub.verify_token': 'localdukan-whatsapp-verify',
    'hub.challenge': 'CHALLENGE_123',
  });
  assert.equal(challenge.verified, true);
  assert.equal(challenge.challenge, 'CHALLENGE_123');

  const events = whatsappService.parseWebhookPayload({
    entry: [
      {
        changes: [
          {
            value: {
              messages: [
                {
                  id: 'wamid.1',
                  from: '923001234567',
                  type: 'interactive',
                  interactive: {
                    button_reply: { id: 'ACCEPT_order-99', title: '1 - Accept Order' },
                  },
                },
                {
                  id: 'wamid.2',
                  from: '923007654321',
                  type: 'text',
                  text: { body: 'nahi' },
                },
              ],
            },
          },
        ],
      },
    ],
  });

  assert.equal(events.length, 2);
  assert.equal(events[0].decision, 'accept');
  assert.equal(events[0].orderId, 'order-99');
  assert.equal(events[0].senderPhone, '+923001234567');
  assert.equal(events[1].decision, 'reject');
  assert.equal(events[1].senderPhone, '+923007654321');
});

test('Twilio TwiML generation builds valid VoiceResponse XML', () => {
  const twiml = twilioService.generateOrderRelayTwiml({
    order: {
      id: 'ord-1',
      orderNumber: 'LD-20261126-ABC123',
      totalAmount: 450,
      items: [{ name: 'Aloo', quantity: 2, unit: 'kg' }],
    },
    vendor: { ownerName: 'Haji Akram', shopName: 'Akram Sabzi' },
    actionUrl: 'https://api.localdukan.pk/api/orders/relay/twilio/gather?orderId=ord-1',
  });
  assert.match(twiml, /<Gather[^>]*numDigits="1"/);
  assert.match(twiml, /LocalDukan/);

  const gatherXml = twilioService.generateGatherResponseTwiml({
    digit: '1',
    orderNumber: 'LD-20261126-ABC123',
  });
  assert.match(gatherXml, /confirmed/i);
});

test('JazzCash HMAC-SHA256 secure hash generation is deterministic', () => {
  const hash1 = paymentService.generateJazzCashSecureHash(
    { pp_Amount: '10000', pp_MerchantID: 'MC123', pp_TxnRefNo: 'T123' },
    'test-salt'
  );
  const hash2 = paymentService.generateJazzCashSecureHash(
    { pp_TxnRefNo: 'T123', pp_MerchantID: 'MC123', pp_Amount: '10000', pp_SecureHash: 'IGNORE' },
    'test-salt'
  );
  assert.equal(hash1, hash2);
  assert.equal(hash1.length, 64);
});

test('Model builders produce expected schema shapes', () => {
  assert.ok(UserModel.buildUserData);
  assert.ok(VendorModel.buildVendorData);
  assert.ok(ProductModel.buildProductData);
  assert.ok(CategoryModel.buildCategoryData);
  assert.ok(ReviewModel.buildReviewData);
  assert.ok(vendorRelayService.triggerOrderRelay);

  const orderDoc = OrderModel.buildOrderData({
    customerId: 'cust-1',
    vendorId: 'vend-1',
    vendorModel: VENDOR_MODELS.MANAGED,
    items: [{ productId: 'p1', name: 'Milk', price: 200, unit: 'liter', quantity: 2 }],
    subtotal: 400,
    deliveryFee: 50,
    managementFee: 20,
    totalAmount: 450,
    paymentMethod: PAYMENT_METHODS.JAZZCASH,
    deliveryAddress: 'House 12, Block B, Lahore',
    customerLocation: { lat: 31.45, lng: 74.27 },
    vendorLocation: { lat: 31.46, lng: 74.28 },
  });

  assert.equal(orderDoc.status, ORDER_STATUS.PENDING);
  assert.equal(orderDoc.relayStatus, 'whatsapp_sent');
  assert.ok(orderDoc.timestamps.placedAt);
});

test('Express HTTP server mounts routes, health check, validation, auth guard, and 404 handler', async () => {
  const server = app.listen(0);
  try {
    const healthRes = await makeRequest(server, { path: '/health' });
    assert.equal(healthRes.status, 200);
    assert.equal(healthRes.body.success, true);
    assert.equal(healthRes.body.status, 'ok');

    const rootRes = await makeRequest(server, { path: '/' });
    assert.equal(rootRes.status, 200);
    assert.equal(rootRes.body.database, 'Firebase Firestore');

    const unauthOrderRes = await makeRequest(server, {
      method: 'POST',
      path: '/api/orders',
      body: {},
    });
    assert.equal(unauthOrderRes.status, 401);
    assert.equal(unauthOrderRes.body.code, 'MISSING_AUTH_TOKEN');

    const validationRes = await makeRequest(server, {
      method: 'GET',
      path: '/api/customers/vendors/nearby?lat=999&lng=74.3',
    });
    assert.equal(validationRes.status, 422);
    assert.equal(validationRes.body.code, 'VALIDATION_ERROR');

    const waChallengeRes = await makeRequest(server, {
      method: 'GET',
      path: '/api/orders/relay/whatsapp/webhook?hub.mode=subscribe&hub.verify_token=localdukan-whatsapp-verify&hub.challenge=987654',
    });
    assert.equal(waChallengeRes.status, 200);
    assert.equal(String(waChallengeRes.body), '987654');

    const notFoundRes = await makeRequest(server, { path: '/api/nonexistent-endpoint' });
    assert.equal(notFoundRes.status, 404);
    assert.equal(notFoundRes.body.code, 'ROUTE_NOT_FOUND');
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});
