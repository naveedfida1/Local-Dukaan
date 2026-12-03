const twilio = require('twilio');
const { v4: uuidv4 } = require('uuid');
const { env, isPlaceholder } = require('../config/env');
const { normalizePhoneNumber } = require('../utils/helpers');

let cachedClient = null;

const isConfigured = () =>
  !isPlaceholder(env.TWILIO_ACCOUNT_SID) &&
  !isPlaceholder(env.TWILIO_AUTH_TOKEN) &&
  !isPlaceholder(env.TWILIO_PHONE_NUMBER);

const getClient = () => {
  if (!isConfigured()) return null;
  if (!cachedClient) {
    cachedClient = twilio(env.TWILIO_ACCOUNT_SID, env.TWILIO_AUTH_TOKEN);
  }
  return cachedClient;
};

const generateOrderRelayTwiml = ({ order, vendor, actionUrl }) => {
  const VoiceResponse = twilio.twiml.VoiceResponse;
  const response = new VoiceResponse();

  const itemsSpeech = (order.items || [])
    .map((item) => `${item.quantity} ${item.unit} ${item.name}`)
    .join(', ');

  const promptText =
    `Assalam-o-Alaikum ${vendor.ownerName || vendor.shopName}. ` +
    `You have a new order on LocalDukan. ` +
    `Order number ${order.orderNumber}. ` +
    `Items: ${itemsSpeech}. ` +
    `Total amount is ${order.totalAmount} rupees. ` +
    `To accept this order, press 1. To reject this order, press 2.`;

  if (actionUrl) {
    const gather = response.gather({
      numDigits: 1,
      action: actionUrl,
      method: 'POST',
      timeout: 12,
    });
    gather.say({ voice: 'Polly.Aditi', language: 'en-IN' }, promptText);
    response.say(
      { voice: 'Polly.Aditi', language: 'en-IN' },
      'We did not receive your response. Our LocalDukan support team will follow up shortly. Goodbye.'
    );
  } else {
    response.say({ voice: 'Polly.Aditi', language: 'en-IN' }, promptText);
    response.pause({ length: 2 });
    response.say(
      { voice: 'Polly.Aditi', language: 'en-IN' },
      'Please reply on WhatsApp or await a call from our LocalDukan team. Khuda Hafiz.'
    );
  }

  return response.toString();
};

const generateGatherResponseTwiml = ({ digit, orderNumber }) => {
  const VoiceResponse = twilio.twiml.VoiceResponse;
  const response = new VoiceResponse();

  if (String(digit) === '1') {
    response.say(
      { voice: 'Polly.Aditi', language: 'en-IN' },
      `Thank you! Order ${orderNumber || ''} has been confirmed. Please start preparing the items. Khuda Hafiz.`
    );
  } else if (String(digit) === '2') {
    response.say(
      { voice: 'Polly.Aditi', language: 'en-IN' },
      `Order ${orderNumber || ''} has been rejected. Thank you for letting us know. Khuda Hafiz.`
    );
  } else {
    response.say(
      { voice: 'Polly.Aditi', language: 'en-IN' },
      'Invalid input received. Our LocalDukan support agent will call you shortly. Khuda Hafiz.'
    );
  }

  response.hangup();
  return response.toString();
};

const makeOrderRelayCall = async ({ to, order, vendor, callbackBaseUrl }) => {
  const recipient = normalizePhoneNumber(to || vendor?.phone);
  if (!recipient) {
    throw new Error('Valid vendor phone number is required for Twilio voice call');
  }

  const baseUrl = (callbackBaseUrl || env.TWILIO_WEBHOOK_BASE_URL || '').replace(/\/+$/, '');
  const gatherActionUrl = baseUrl
    ? `${baseUrl}/api/orders/relay/twilio/gather?orderId=${encodeURIComponent(order.id)}`
    : null;
  const statusCallbackUrl = baseUrl
    ? `${baseUrl}/api/orders/relay/twilio/status?orderId=${encodeURIComponent(order.id)}`
    : null;

  const twiml = generateOrderRelayTwiml({
    order,
    vendor,
    actionUrl: gatherActionUrl,
  });

  if (!isConfigured()) {
    console.info(`[Twilio Sandbox] Voice call to ${recipient} for order ${order.orderNumber}`);
    return {
      success: true,
      configured: false,
      simulated: true,
      callSid: `sim_call_${uuidv4()}`,
      to: recipient,
      twiml,
    };
  }

  const client = getClient();
  const callParams = {
    to: recipient,
    from: env.TWILIO_PHONE_NUMBER,
    twiml,
    timeout: 30,
  };

  if (statusCallbackUrl) {
    callParams.statusCallback = statusCallbackUrl;
    callParams.statusCallbackEvent = ['initiated', 'ringing', 'answered', 'completed'];
    callParams.statusCallbackMethod = 'POST';
  }

  try {
    const call = await client.calls.create(callParams);
    return {
      success: true,
      configured: true,
      simulated: false,
      callSid: call.sid,
      status: call.status,
      to: recipient,
    };
  } catch (err) {
    return {
      success: false,
      configured: true,
      simulated: false,
      error: err.message || 'Twilio voice call failed',
      code: err.code || null,
      to: recipient,
    };
  }
};

const sendSmsFallback = async ({ to, message }) => {
  const recipient = normalizePhoneNumber(to);
  if (!recipient) {
    throw new Error('Valid phone number is required for SMS');
  }

  if (!isConfigured()) {
    console.info(`[Twilio Sandbox] SMS to ${recipient}: ${message}`);
    return {
      success: true,
      configured: false,
      simulated: true,
      sid: `sim_sms_${uuidv4()}`,
      to: recipient,
    };
  }

  const client = getClient();
  const sms = await client.messages.create({
    to: recipient,
    from: env.TWILIO_PHONE_NUMBER,
    body: message,
  });

  return {
    success: true,
    configured: true,
    simulated: false,
    sid: sms.sid,
    status: sms.status,
    to: recipient,
  };
};

const getCallStatus = async (callSid) => {
  if (!isConfigured() || !callSid || String(callSid).startsWith('sim_')) {
    return { sid: callSid, status: 'simulated' };
  }
  const client = getClient();
  const call = await client.calls(callSid).fetch();
  return {
    sid: call.sid,
    status: call.status,
    duration: call.duration,
    to: call.to,
  };
};

module.exports = {
  isConfigured,
  generateOrderRelayTwiml,
  generateGatherResponseTwiml,
  makeOrderRelayCall,
  sendSmsFallback,
  getCallStatus,
};
