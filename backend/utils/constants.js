const COLLECTIONS = Object.freeze({
  USERS: 'users',
  VENDORS: 'vendors',
  PRODUCTS: 'products',
  CATEGORIES: 'categories',
  ORDERS: 'orders',
  REVIEWS: 'reviews',
  PAYMENTS: 'payments',
  RELAY_LOGS: 'relayLogs',
  NOTIFICATIONS: 'notifications',
  ADMIN_ALERTS: 'adminAlerts',
});

const ROLES = Object.freeze({
  CUSTOMER: 'customer',
  VENDOR: 'vendor',
  ADMIN: 'admin',
});

const VENDOR_MODELS = Object.freeze({
  SELF_SERVICE: 'self-service',
  MANAGED: 'managed',
});

const SHOP_TYPES = Object.freeze([
  'sabzi',
  'doodh',
  'qasai',
  'kiryana',
  'fruit',
  'bakery',
  'general',
]);

const ORDER_STATUS = Object.freeze({
  PENDING: 'pending',
  CONFIRMED: 'confirmed',
  PREPARING: 'preparing',
  READY: 'ready',
  OUT_FOR_DELIVERY: 'out_for_delivery',
  DELIVERED: 'delivered',
  CANCELLED: 'cancelled',
  REJECTED: 'rejected',
});

const ORDER_STATUS_LIST = Object.freeze(Object.values(ORDER_STATUS));

const ORDER_STATUS_TRANSITIONS = Object.freeze({
  [ORDER_STATUS.PENDING]: [
    ORDER_STATUS.CONFIRMED,
    ORDER_STATUS.CANCELLED,
    ORDER_STATUS.REJECTED,
  ],
  [ORDER_STATUS.CONFIRMED]: [
    ORDER_STATUS.PREPARING,
    ORDER_STATUS.READY,
    ORDER_STATUS.CANCELLED,
    ORDER_STATUS.REJECTED,
  ],
  [ORDER_STATUS.PREPARING]: [
    ORDER_STATUS.READY,
    ORDER_STATUS.OUT_FOR_DELIVERY,
    ORDER_STATUS.CANCELLED,
  ],
  [ORDER_STATUS.READY]: [
    ORDER_STATUS.OUT_FOR_DELIVERY,
    ORDER_STATUS.DELIVERED,
    ORDER_STATUS.CANCELLED,
  ],
  [ORDER_STATUS.OUT_FOR_DELIVERY]: [
    ORDER_STATUS.DELIVERED,
    ORDER_STATUS.CANCELLED,
  ],
  [ORDER_STATUS.DELIVERED]: [],
  [ORDER_STATUS.CANCELLED]: [],
  [ORDER_STATUS.REJECTED]: [],
});

const TERMINAL_ORDER_STATUSES = Object.freeze([
  ORDER_STATUS.DELIVERED,
  ORDER_STATUS.CANCELLED,
  ORDER_STATUS.REJECTED,
]);

const PAYMENT_METHODS = Object.freeze({
  COD: 'cod',
  JAZZCASH: 'jazzcash',
  EASYPAISA: 'easypaisa',
});

const PAYMENT_METHOD_LIST = Object.freeze(Object.values(PAYMENT_METHODS));

const PAYMENT_STATUS = Object.freeze({
  PENDING: 'pending',
  COD_PENDING: 'cod_pending',
  PAID: 'paid',
  FAILED: 'failed',
  REFUNDED: 'refunded',
});

const PAYMENT_STATUS_LIST = Object.freeze(Object.values(PAYMENT_STATUS));

const RELAY_STATUS = Object.freeze({
  NOT_REQUIRED: 'not_required',
  WHATSAPP_SENT: 'whatsapp_sent',
  AWAITING_RESPONSE: 'awaiting_response',
  CALL_INITIATED: 'call_initiated',
  CALL_COMPLETED: 'call_completed',
  ADMIN_ALERTED: 'admin_alerted',
  CONFIRMED: 'confirmed',
  REJECTED: 'rejected',
  FAILED: 'failed',
});

const PRODUCT_UNITS = Object.freeze([
  'kg',
  'g',
  'liter',
  'ml',
  'dozen',
  'piece',
  'pack',
  'bundle',
]);

const DEFAULT_DELIVERY_RADIUS_KM = 5;
const MAX_DELIVERY_RADIUS_KM = 50;
const DEFAULT_MANAGEMENT_FEE_PERCENT = 5;
const DEFAULT_DELIVERY_FEE_PKR = 50;
const EARTH_RADIUS_KM = 6371;

const HTTP_STATUS = Object.freeze({
  OK: 200,
  CREATED: 201,
  BAD_REQUEST: 400,
  UNAUTHORIZED: 401,
  FORBIDDEN: 403,
  NOT_FOUND: 404,
  CONFLICT: 409,
  UNPROCESSABLE_ENTITY: 422,
  TOO_MANY_REQUESTS: 429,
  INTERNAL_SERVER_ERROR: 500,
  BAD_GATEWAY: 502,
  SERVICE_UNAVAILABLE: 503,
});

const DEFAULT_CATEGORIES = Object.freeze([
  {
    id: 'sabzi',
    name: 'Fresh Vegetables (Sabzi)',
    icon: '🥬',
    description: 'Daily farm-fresh vegetables from neighborhood sabzi walas',
    sortOrder: 1,
  },
  {
    id: 'fruit',
    name: 'Fresh Fruits',
    icon: '🍎',
    description: 'Seasonal local and imported fruits',
    sortOrder: 2,
  },
  {
    id: 'doodh-dairy',
    name: 'Milk & Dairy (Doodh)',
    icon: '🥛',
    description: 'Fresh milk, yogurt (dahi), butter, and desi ghee',
    sortOrder: 3,
  },
  {
    id: 'qasai-meat',
    name: 'Meat & Poultry (Qasai)',
    icon: '🥩',
    description: 'Fresh halal mutton, beef, and chicken cuts',
    sortOrder: 4,
  },
  {
    id: 'kiryana',
    name: 'Kiryana & Staples',
    icon: '🛒',
    description: 'Atta, rice, daal, cooking oil, spices, and household essentials',
    sortOrder: 5,
  },
  {
    id: 'bakery',
    name: 'Bakery & Naan',
    icon: '🥖',
    description: 'Fresh bread, eggs, rusks, and local bakery items',
    sortOrder: 6,
  },
  {
    id: 'beverages',
    name: 'Beverages & Snacks',
    icon: '🥤',
    description: 'Tea, juices, cold drinks, and snacks',
    sortOrder: 7,
  },
]);

module.exports = {
  COLLECTIONS,
  ROLES,
  VENDOR_MODELS,
  SHOP_TYPES,
  ORDER_STATUS,
  ORDER_STATUS_LIST,
  ORDER_STATUS_TRANSITIONS,
  TERMINAL_ORDER_STATUSES,
  PAYMENT_METHODS,
  PAYMENT_METHOD_LIST,
  PAYMENT_STATUS,
  PAYMENT_STATUS_LIST,
  RELAY_STATUS,
  PRODUCT_UNITS,
  DEFAULT_DELIVERY_RADIUS_KM,
  MAX_DELIVERY_RADIUS_KM,
  DEFAULT_MANAGEMENT_FEE_PERCENT,
  DEFAULT_DELIVERY_FEE_PKR,
  EARTH_RADIUS_KM,
  HTTP_STATUS,
  DEFAULT_CATEGORIES,
};
