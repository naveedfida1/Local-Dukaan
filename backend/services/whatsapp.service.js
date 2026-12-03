const axios = require('axios');
const { v4: uuidv4 } = require('uuid');
const { env, isPlaceholder } = require('../config/env');
const { formatPhoneForWhatsApp, normalizePhoneNumber } = require('../utils/helpers');

const isConfigured = () =>
  !isPlaceholder(env.WHATSAPP_API_URL) &&
  !isPlaceholder(env.WHATSAPP_ACCESS_TOKEN) &&
  !isPlaceholder(env.WHATSAPP_PHONE_NUMBER_ID);

const getMessagesEndpoint = () =>
  `${env.WHATSAPP_API_URL}/${env.WHATSAPP_PHONE_NUMBER_ID}/messages`;

const getHeaders = () => ({
  Authorization: `Bearer ${env.WHATSAPP_ACCESS_TOKEN}`,
  'Content-Type': 'application/json',
});

const sendTextMessage = async ({ to, message, previewUrl = false }) => {
  const recipient = formatPhoneForWhatsApp(to);
  if (!recipient) {
    throw new Error('Valid WhatsApp recipient phone number is required');
  }

  if (!isConfigured()) {
    console.info(`[WhatsApp Sandbox] Text to +${recipient}: ${message}`);
    return {
      success: true,
      configured: false,
      simulated: true,
      messageId: `sim_wa_${uuidv4()}`,
      recipient: `+${recipient}`,
    };
  }

  const payload = {
    messaging_product: 'whatsapp',
    recipient_type: 'individual',
    to: recipient,
    type: 'text',
    text: {
      preview_url: Boolean(previewUrl),
      body: message,
    },
  };

  const response = await axios.post(getMessagesEndpoint(), payload, {
    headers: getHeaders(),
    timeout: 15000,
  });

  return {
    success: true,
    configured: true,
    simulated: false,
    messageId: response.data?.messages?.[0]?.id || null,
    recipient: `+${recipient}`,
    raw: response.data,
  };
};

const sendTemplateMessage = async ({
  to,
  templateName,
  languageCode = 'en_US',
  components = [],
}) => {
  const recipient = formatPhoneForWhatsApp(to);
  if (!recipient) {
    throw new Error('Valid WhatsApp recipient phone number is required');
  }

  if (!isConfigured()) {
    console.info(`[WhatsApp Sandbox] Template '${templateName}' to +${recipient}`);
    return {
      success: true,
      configured: false,
      simulated: true,
      messageId: `sim_wa_${uuidv4()}`,
      recipient: `+${recipient}`,
    };
  }

  const payload = {
    messaging_product: 'whatsapp',
    to: recipient,
    type: 'template',
    template: {
      name: templateName,
      language: { code: languageCode },
      ...(components.length > 0 ? { components } : {}),
    },
  };

  const response = await axios.post(getMessagesEndpoint(), payload, {
    headers: getHeaders(),
    timeout: 15000,
  });

  return {
    success: true,
    configured: true,
    simulated: false,
    messageId: response.data?.messages?.[0]?.id || null,
    recipient: `+${recipient}`,
    raw: response.data,
  };
};

const sendInteractiveButtons = async ({
  to,
  headerText,
  bodyText,
  footerText,
  buttons = [],
}) => {
  const recipient = formatPhoneForWhatsApp(to);
  if (!recipient) {
    throw new Error('Valid WhatsApp recipient phone number is required');
  }

  if (!isConfigured()) {
    console.info(`[WhatsApp Sandbox] Interactive message to +${recipient}: ${bodyText}`);
    return {
      success: true,
      configured: false,
      simulated: true,
      messageId: `sim_wa_${uuidv4()}`,
      recipient: `+${recipient}`,
    };
  }

  const payload = {
    messaging_product: 'whatsapp',
    recipient_type: 'individual',
    to: recipient,
    type: 'interactive',
    interactive: {
      type: 'button',
      ...(headerText ? { header: { type: 'text', text: headerText.slice(0, 60) } } : {}),
      body: { text: bodyText.slice(0, 1024) },
      ...(footerText ? { footer: { text: footerText.slice(0, 60) } } : {}),
      action: {
        buttons: buttons.slice(0, 3).map((btn) => ({
          type: 'reply',
          reply: {
            id: String(btn.id).slice(0, 256),
            title: String(btn.title).slice(0, 20),
          },
        })),
      },
    },
  };

  const response = await axios.post(getMessagesEndpoint(), payload, {
    headers: getHeaders(),
    timeout: 15000,
  });

  return {
    success: true,
    configured: true,
    simulated: false,
    messageId: response.data?.messages?.[0]?.id || null,
    recipient: `+${recipient}`,
    raw: response.data,
  };
};

const formatOrderMessageBody = ({ vendor, order }) => {
  const itemLines = (order.items || [])
    .map((item, idx) => `${idx + 1}. ${item.name} x${item.quantity} (${item.unit}) - Rs.${item.subtotal}`)
    .join('\n');

  return [
    `Assalam-o-Alaikum ${vendor.ownerName || vendor.shopName}!`,
    `LocalDukan par naya order aaya hai:`,
    `Order #: ${order.orderNumber}`,
    `Customer: ${order.customerName || 'Customer'} (${order.customerPhone || 'N/A'})`,
    `Items:\n${itemLines}`,
    `Total: Rs. ${order.totalAmount} (${String(order.paymentMethod || 'cod').toUpperCase()})`,
    `Delivery Address: ${order.deliveryAddress}`,
    order.notes ? `Notes: ${order.notes}` : null,
    '',
    'Qabool karne ke liye "1" (ACCEPT) ya reject ke liye "2" (REJECT) reply karein.',
  ]
    .filter((line) => line !== null)
    .join('\n');
};

const sendOrderRelayMessage = async ({ vendor, order }) => {
  const bodyText = formatOrderMessageBody({ vendor, order });

  try {
    return await sendInteractiveButtons({
      to: vendor.phone,
      headerText: `New Order ${order.orderNumber}`,
      bodyText,
      footerText: 'LocalDukan Zero-Tech Relay',
      buttons: [
        { id: `ACCEPT_${order.id}`, title: '1 - Accept Order' },
        { id: `REJECT_${order.id}`, title: '2 - Reject Order' },
      ],
    });
  } catch (err) {
    // Fallback to plain text if interactive buttons fail (e.g. outside 24h window or template constraints)
    try {
      return await sendTextMessage({ to: vendor.phone, message: bodyText });
    } catch (fallbackErr) {
      return {
        success: false,
        configured: isConfigured(),
        simulated: false,
        error: fallbackErr.response?.data?.error?.message || fallbackErr.message || err.message,
      };
    }
  }
};

const verifyChallenge = (query = {}) => {
  const mode = query['hub.mode'];
  const token = query['hub.verify_token'];
  const challenge = query['hub.challenge'];

  if (mode === 'subscribe' && token === env.WHATSAPP_VERIFY_TOKEN) {
    return { verified: true, challenge };
  }
  return { verified: false, challenge: null };
};

const parseDecisionText = (rawText) => {
  const normalized = String(rawText || '').trim().toLowerCase();
  if (!normalized) return { decision: null, orderId: null };

  if (normalized.startsWith('accept_')) {
    return { decision: 'accept', orderId: rawText.slice(7).trim() };
  }
  if (normalized.startsWith('reject_')) {
    return { decision: 'reject', orderId: rawText.slice(7).trim() };
  }

  const acceptKeywords = ['1', 'yes', 'ha', 'haan', 'han', 'accept', 'ok', 'confirm', 'qabool'];
  const rejectKeywords = ['2', 'no', 'na', 'nahi', 'reject', 'cancel', 'decline'];

  const tokens = normalized.split(/\s+/);
  const firstToken = tokens[0];
  const explicitOrderId = tokens.length > 1 ? tokens[1] : null;

  if (acceptKeywords.includes(firstToken) || acceptKeywords.includes(normalized)) {
    return { decision: 'accept', orderId: explicitOrderId };
  }
  if (rejectKeywords.includes(firstToken) || rejectKeywords.includes(normalized)) {
    return { decision: 'reject', orderId: explicitOrderId };
  }

  return { decision: null, orderId: null };
};

/**
 * Parses incoming Meta WhatsApp Business Cloud API webhook messages.
 */
const parseWebhookPayload = (body = {}) => {
  const events = [];
  const entries = Array.isArray(body.entry) ? body.entry : [];

  for (const entry of entries) {
    const changes = Array.isArray(entry.changes) ? entry.changes : [];
    for (const change of changes) {
      const messages = Array.isArray(change.value?.messages) ? change.value.messages : [];
      for (const msg of messages) {
        const senderPhone = normalizePhoneNumber(msg.from ? `+${msg.from}` : '');
        let rawReply = '';

        if (msg.type === 'interactive') {
          rawReply =
            msg.interactive?.button_reply?.id ||
            msg.interactive?.list_reply?.id ||
            msg.interactive?.button_reply?.title ||
            '';
        } else if (msg.type === 'button') {
          rawReply = msg.button?.payload || msg.button?.text || '';
        } else if (msg.type === 'text') {
          rawReply = msg.text?.body || '';
        }

        const { decision, orderId } = parseDecisionText(rawReply);
        events.push({
          messageId: msg.id,
          senderPhone,
          rawReply,
          decision,
          orderId,
          timestamp: msg.timestamp || null,
        });
      }
    }
  }

  // Also support simplified direct webhook payload for testing/sandbox
  if (events.length === 0 && body.from && (body.text || body.decision)) {
    const rawReply = body.text || body.decision;
    const { decision, orderId } = parseDecisionText(rawReply);
    events.push({
      messageId: body.messageId || `manual_${uuidv4()}`,
      senderPhone: normalizePhoneNumber(body.from),
      rawReply,
      decision: decision || (body.decision === 'accept' || body.decision === 'reject' ? body.decision : null),
      orderId: body.orderId || orderId,
      timestamp: new Date().toISOString(),
    });
  }

  return events;
};

module.exports = {
  isConfigured,
  sendTextMessage,
  sendTemplateMessage,
  sendInteractiveButtons,
  sendOrderRelayMessage,
  verifyChallenge,
  parseWebhookPayload,
  parseDecisionText,
};
