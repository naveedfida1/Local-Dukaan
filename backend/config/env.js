const path = require('path');
const dotenv = require('dotenv');

dotenv.config({ path: path.resolve(process.cwd(), '.env') });

const parseInteger = (value, fallback) => {
  if (value === undefined || value === null || value === '') return fallback;
  const parsed = Number.parseInt(value, 10);
  return Number.isNaN(parsed) ? fallback : parsed;
};

const normalizePrivateKey = (key) => {
  if (!key) return '';
  return key.replace(/\\n/g, '\n');
};

const env = {
  NODE_ENV: process.env.NODE_ENV || 'development',
  PORT: parseInteger(process.env.PORT, 5000),
  CORS_ORIGIN: process.env.CORS_ORIGIN || '*',

  // Firebase Admin SDK
  FIREBASE_PROJECT_ID: process.env.FIREBASE_PROJECT_ID || '',
  FIREBASE_CLIENT_EMAIL: process.env.FIREBASE_CLIENT_EMAIL || '',
  FIREBASE_PRIVATE_KEY: normalizePrivateKey(process.env.FIREBASE_PRIVATE_KEY),
  FIREBASE_STORAGE_BUCKET:
    process.env.FIREBASE_STORAGE_BUCKET ||
    (process.env.FIREBASE_PROJECT_ID ? `${process.env.FIREBASE_PROJECT_ID}.appspot.com` : ''),
  FIRESTORE_EMULATOR_HOST: process.env.FIRESTORE_EMULATOR_HOST || '',

  // WhatsApp Business API
  WHATSAPP_API_URL: (process.env.WHATSAPP_API_URL || 'https://graph.facebook.com/v19.0').replace(/\/+$/, ''),
  WHATSAPP_ACCESS_TOKEN: process.env.WHATSAPP_ACCESS_TOKEN || '',
  WHATSAPP_PHONE_NUMBER_ID: process.env.WHATSAPP_PHONE_NUMBER_ID || '',
  WHATSAPP_VERIFY_TOKEN: process.env.WHATSAPP_VERIFY_TOKEN || 'localdukan-whatsapp-verify',

  // Twilio Voice API
  TWILIO_ACCOUNT_SID: process.env.TWILIO_ACCOUNT_SID || '',
  TWILIO_AUTH_TOKEN: process.env.TWILIO_AUTH_TOKEN || '',
  TWILIO_PHONE_NUMBER: process.env.TWILIO_PHONE_NUMBER || '',
  TWILIO_WEBHOOK_BASE_URL: (process.env.TWILIO_WEBHOOK_BASE_URL || '').replace(/\/+$/, ''),

  // JazzCash
  JAZZCASH_MERCHANT_ID: process.env.JAZZCASH_MERCHANT_ID || '',
  JAZZCASH_PASSWORD: process.env.JAZZCASH_PASSWORD || '',
  JAZZCASH_SALT: process.env.JAZZCASH_SALT || '',
  JAZZCASH_API_URL:
    process.env.JAZZCASH_API_URL ||
    'https://sandbox.jazzcash.com.pk/ApplicationAPI/API/2.0/Purchase/DoMWalletTransaction',
  JAZZCASH_RETURN_URL: process.env.JAZZCASH_RETURN_URL || '',

  // EasyPaisa
  EASYPAISA_STORE_ID: process.env.EASYPAISA_STORE_ID || '',
  EASYPAISA_TOKEN: process.env.EASYPAISA_TOKEN || '',
  EASYPAISA_API_URL:
    process.env.EASYPAISA_API_URL ||
    'https://easypaystg.easypaisa.com.pk/easypay-service/rest/v4/initiate-ma-transaction',
  EASYPAISA_ACCOUNT_NUM: process.env.EASYPAISA_ACCOUNT_NUM || '',

  // Google Maps
  GOOGLE_MAPS_API_KEY: process.env.GOOGLE_MAPS_API_KEY || '',

  // Zero-Tech Relay & Rate Limiting
  ADMIN_ALERT_PHONE: process.env.ADMIN_ALERT_PHONE || '',
  RELAY_WAIT_TIMEOUT_MS: parseInteger(process.env.RELAY_WAIT_TIMEOUT_MS, 5 * 60 * 1000),
  RATE_LIMIT_WINDOW_MS: parseInteger(process.env.RATE_LIMIT_WINDOW_MS, 15 * 60 * 1000),
  RATE_LIMIT_MAX: parseInteger(process.env.RATE_LIMIT_MAX, 200),
};

const REQUIRED_FIREBASE_KEYS = [
  'FIREBASE_PROJECT_ID',
  'FIREBASE_CLIENT_EMAIL',
  'FIREBASE_PRIVATE_KEY',
];

const OPTIONAL_GROUPS = {
  whatsapp: ['WHATSAPP_API_URL', 'WHATSAPP_ACCESS_TOKEN', 'WHATSAPP_PHONE_NUMBER_ID'],
  twilio: ['TWILIO_ACCOUNT_SID', 'TWILIO_AUTH_TOKEN', 'TWILIO_PHONE_NUMBER'],
  jazzcash: ['JAZZCASH_MERCHANT_ID', 'JAZZCASH_PASSWORD', 'JAZZCASH_SALT'],
  easypaisa: ['EASYPAISA_STORE_ID', 'EASYPAISA_TOKEN'],
  googleMaps: ['GOOGLE_MAPS_API_KEY'],
};

const isPlaceholder = (val) =>
  !val ||
  val.includes('your-') ||
  val.includes('YOUR_PRIVATE_KEY_HERE') ||
  val.startsWith('ACxxxx');

const getIntegrationStatus = () => ({
  firebase:
    Boolean(env.FIRESTORE_EMULATOR_HOST) ||
    REQUIRED_FIREBASE_KEYS.every((key) => !isPlaceholder(env[key])),
  whatsapp: OPTIONAL_GROUPS.whatsapp.every((key) => !isPlaceholder(env[key])),
  twilio: OPTIONAL_GROUPS.twilio.every((key) => !isPlaceholder(env[key])),
  jazzcash: OPTIONAL_GROUPS.jazzcash.every((key) => !isPlaceholder(env[key])),
  easypaisa: OPTIONAL_GROUPS.easypaisa.every((key) => !isPlaceholder(env[key])),
  googleMaps: OPTIONAL_GROUPS.googleMaps.every((key) => !isPlaceholder(env[key])),
});

const validateEnv = ({ strict = env.NODE_ENV === 'production', silent = false } = {}) => {
  const errors = [];
  const warnings = [];

  if (!Number.isInteger(env.PORT) || env.PORT < 1 || env.PORT > 65535) {
    errors.push(`Invalid PORT value: ${process.env.PORT}. Must be between 1 and 65535.`);
  }

  if (!Number.isInteger(env.RELAY_WAIT_TIMEOUT_MS) || env.RELAY_WAIT_TIMEOUT_MS < 1000) {
    errors.push('RELAY_WAIT_TIMEOUT_MS must be an integer >= 1000.');
  }

  const missingFirebase = REQUIRED_FIREBASE_KEYS.filter((key) => isPlaceholder(env[key]));
  if (missingFirebase.length > 0 && !env.FIRESTORE_EMULATOR_HOST) {
    const message = `Missing Firebase Admin credentials: ${missingFirebase.join(', ')}`;
    if (strict) {
      errors.push(message);
    } else {
      warnings.push(`${message}. Running without live Firestore credentials.`);
    }
  }

  for (const [service, keys] of Object.entries(OPTIONAL_GROUPS)) {
    const missing = keys.filter((key) => isPlaceholder(env[key]));
    if (missing.length > 0) {
      warnings.push(
        `[${service}] not fully configured (missing: ${missing.join(', ')}). Sandbox/fallback mode active.`
      );
    }
  }

  if (!silent) {
    warnings.forEach((w) => console.warn(`[ENV WARNING] ${w}`));
  }

  if (errors.length > 0) {
    const error = new Error(`Environment validation failed:\n- ${errors.join('\n- ')}`);
    error.validationErrors = errors;
    throw error;
  }

  return {
    valid: true,
    errors,
    warnings,
    integrations: getIntegrationStatus(),
  };
};

module.exports = {
  env,
  validateEnv,
  getIntegrationStatus,
  isPlaceholder,
};
