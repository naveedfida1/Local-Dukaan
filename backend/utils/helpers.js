const { v4: uuidv4 } = require('uuid');
const { VENDOR_MODELS, DEFAULT_DELIVERY_FEE_PKR } = require('./constants');

const roundCurrency = (amount) => {
  const num = Number(amount);
  if (!Number.isFinite(num)) return 0;
  return Math.round((num + Number.EPSILON) * 100) / 100;
};

/**
 * Normalizes Pakistani & international phone numbers to E.164 format (+92...).
 */
const normalizePhoneNumber = (phone) => {
  if (!phone || typeof phone !== 'string') return '';
  const cleaned = phone.trim().replace(/[\s\-().]/g, '');
  if (!cleaned) return '';

  if (/^0092\d{10}$/.test(cleaned)) {
    return `+92${cleaned.slice(4)}`;
  }
  if (/^\+920?3\d{9}$/.test(cleaned)) {
    const digits = cleaned.replace(/^\+920?/, '');
    return `+92${digits}`;
  }
  if (/^923\d{9}$/.test(cleaned)) {
    return `+${cleaned}`;
  }
  if (/^03\d{9}$/.test(cleaned)) {
    return `+92${cleaned.slice(1)}`;
  }
  if (/^3\d{9}$/.test(cleaned)) {
    return `+92${cleaned}`;
  }
  if (/^\+[1-9]\d{6,14}$/.test(cleaned)) {
    return cleaned;
  }
  return cleaned;
};

/**
 * Strips leading '+' for Meta WhatsApp Business Cloud API recipient format.
 */
const formatPhoneForWhatsApp = (phone) => {
  const normalized = normalizePhoneNumber(phone);
  return normalized.replace(/^\+/, '');
};

/**
 * Normalizes coordinates from { lat, lng }, { latitude, longitude }, or Firestore GeoPoint.
 */
const normalizeLocation = (location) => {
  if (!location || typeof location !== 'object') return null;

  const rawLat = location.lat ?? location.latitude ?? location._latitude;
  const rawLng = location.lng ?? location.lon ?? location.longitude ?? location._longitude;

  const lat = Number(rawLat);
  const lng = Number(rawLng);

  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return null;
  if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;

  return { lat, lng };
};

const serializeTimestamp = (ts) => {
  if (!ts) return null;
  if (typeof ts === 'string') return ts;
  if (ts instanceof Date) return ts.toISOString();
  if (typeof ts.toDate === 'function') return ts.toDate().toISOString();
  if (typeof ts._seconds === 'number') {
    return new Date(ts._seconds * 1000).toISOString();
  }
  if (typeof ts.seconds === 'number') {
    return new Date(ts.seconds * 1000).toISOString();
  }
  return null;
};

const serializeFirestoreValue = (value) => {
  if (value === null || value === undefined) return value;
  if (value instanceof Date || typeof value?.toDate === 'function') {
    return serializeTimestamp(value);
  }
  if (
    typeof value === 'object' &&
    (typeof value._seconds === 'number' || typeof value.seconds === 'number')
  ) {
    return serializeTimestamp(value);
  }
  if (
    typeof value === 'object' &&
    (typeof value._latitude === 'number' || typeof value.latitude === 'number') &&
    (typeof value._longitude === 'number' || typeof value.longitude === 'number')
  ) {
    return normalizeLocation(value);
  }
  if (Array.isArray(value)) {
    return value.map(serializeFirestoreValue);
  }
  if (typeof value === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(value)) {
      out[k] = serializeFirestoreValue(v);
    }
    return out;
  }
  return value;
};

const serializeDoc = (docSnap) => {
  if (!docSnap || !docSnap.exists) return null;
  const data = docSnap.data() || {};
  return {
    id: docSnap.id,
    ...serializeFirestoreValue(data),
  };
};

const sanitizeObject = (obj) => {
  if (obj === null || obj === undefined) return obj;
  if (Array.isArray(obj)) {
    return obj.map(sanitizeObject).filter((item) => item !== undefined);
  }
  if (typeof obj === 'object' && !(obj instanceof Date) && typeof obj.toDate !== 'function') {
    // Preserve Firestore FieldValue / GeoPoint sentinel objects intact
    if (obj.constructor && obj.constructor.name && obj.constructor.name !== 'Object') {
      return obj;
    }
    const clean = {};
    for (const [key, value] of Object.entries(obj)) {
      if (value !== undefined) {
        clean[key] = sanitizeObject(value);
      }
    }
    return clean;
  }
  return obj;
};

const generateOrderNumber = () => {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  const suffix = uuidv4().replace(/-/g, '').slice(0, 6).toUpperCase();
  return `LD-${y}${m}${d}-${suffix}`;
};

const calculateOrderTotals = ({
  items = [],
  managementFeePercent = 0,
  deliveryFee = DEFAULT_DELIVERY_FEE_PKR,
  vendorModel = VENDOR_MODELS.SELF_SERVICE,
}) => {
  const subtotal = roundCurrency(
    items.reduce((sum, item) => sum + Number(item.price || 0) * Number(item.quantity || 0), 0)
  );
  const feeRate = Number(managementFeePercent) > 0 ? Number(managementFeePercent) : 0;
  const managementFee =
    vendorModel === VENDOR_MODELS.MANAGED ? roundCurrency((subtotal * feeRate) / 100) : 0;
  const normalizedDeliveryFee = roundCurrency(Math.max(0, Number(deliveryFee) || 0));
  const totalAmount = roundCurrency(subtotal + normalizedDeliveryFee);

  return {
    subtotal,
    managementFee,
    deliveryFee: normalizedDeliveryFee,
    totalAmount,
  };
};

const parsePagination = (query = {}) => {
  const page = Math.max(1, Number.parseInt(query.page, 10) || 1);
  const rawLimit = Number.parseInt(query.limit, 10) || 20;
  const limit = Math.min(100, Math.max(1, rawLimit));
  const offset = (page - 1) * limit;
  return { page, limit, offset };
};

const paginateArray = (items = [], page = 1, limit = 20) => {
  const total = items.length;
  const totalPages = Math.max(1, Math.ceil(total / limit));
  const safePage = Math.min(Math.max(1, page), totalPages);
  const start = (safePage - 1) * limit;
  const paginated = items.slice(start, start + limit);

  return {
    items: paginated,
    pagination: {
      total,
      page: safePage,
      limit,
      totalPages,
      hasNext: safePage < totalPages,
      hasPrev: safePage > 1,
    },
  };
};

const buildSuccessResponse = (res, { statusCode = 200, message = 'Success', data = null, meta } = {}) => {
  const payload = {
    success: true,
    message,
    data,
  };
  if (meta !== undefined) {
    payload.meta = meta;
  }
  return res.status(statusCode).json(payload);
};

const timeStringToMinutes = (str) => {
  if (!str || typeof str !== 'string') return null;
  const match = str.trim().match(/^(\d{1,2}):(\d{2})$/);
  if (!match) return null;
  const hours = Number(match[1]);
  const minutes = Number(match[2]);
  if (hours < 0 || hours > 23 || minutes < 0 || minutes > 59) return null;
  return hours * 60 + minutes;
};

/**
 * Checks whether a vendor is currently open in Pakistan Standard Time (Asia/Karachi).
 */
const isVendorCurrentlyOpen = (operatingHours, now = new Date()) => {
  if (!operatingHours || typeof operatingHours !== 'object') return true;

  const formatter = new Intl.DateTimeFormat('en-US', {
    timeZone: 'Asia/Karachi',
    weekday: 'long',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });

  const parts = formatter.formatToParts(now);
  const partMap = Object.fromEntries(parts.map((p) => [p.type, p.value]));
  const weekday = (partMap.weekday || '').toLowerCase();
  const currentHour = Number(partMap.hour) % 24;
  const currentMinute = Number(partMap.minute);
  const nowMinutes = currentHour * 60 + currentMinute;

  let schedule = operatingHours;
  if (operatingHours[weekday] && typeof operatingHours[weekday] === 'object') {
    schedule = operatingHours[weekday];
  } else if (Array.isArray(operatingHours.days)) {
    const allowedDays = operatingHours.days.map((d) => String(d).toLowerCase());
    if (!allowedDays.includes(weekday)) return false;
  }

  if (schedule.closed === true || schedule.isOpen === false) return false;

  const openMinutes = timeStringToMinutes(schedule.open);
  const closeMinutes = timeStringToMinutes(schedule.close);
  if (openMinutes === null || closeMinutes === null) return true;

  if (closeMinutes >= openMinutes) {
    return nowMinutes >= openMinutes && nowMinutes <= closeMinutes;
  }
  // Overnight operating hours (e.g., 18:00 to 02:00)
  return nowMinutes >= openMinutes || nowMinutes <= closeMinutes;
};

module.exports = {
  roundCurrency,
  normalizePhoneNumber,
  formatPhoneForWhatsApp,
  normalizeLocation,
  serializeTimestamp,
  serializeFirestoreValue,
  serializeDoc,
  sanitizeObject,
  generateOrderNumber,
  calculateOrderTotals,
  parsePagination,
  paginateArray,
  buildSuccessResponse,
  isVendorCurrentlyOpen,
};
