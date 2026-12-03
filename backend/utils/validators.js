const { body, param, query, validationResult } = require('express-validator');
const {
  HTTP_STATUS,
  ORDER_STATUS_LIST,
  PAYMENT_METHOD_LIST,
  PRODUCT_UNITS,
  ROLES,
  SHOP_TYPES,
  VENDOR_MODELS,
} = require('./constants');
const { normalizePhoneNumber } = require('./helpers');
const { AppError } = require('../middleware/errorHandler');

const validateRequest = (req, _res, next) => {
  const errors = validationResult(req);
  if (errors.isEmpty()) return next();

  const formatted = errors.array({ onlyFirstError: true }).map((err) => ({
    field: err.path || err.param,
    message: err.msg,
    value: err.value,
  }));

  return next(
    new AppError(
      'Validation failed',
      HTTP_STATUS.UNPROCESSABLE_ENTITY,
      'VALIDATION_ERROR',
      formatted
    )
  );
};

const isValidPhone = (value) => {
  const normalized = normalizePhoneNumber(String(value || ''));
  return /^\+[1-9]\d{7,14}$/.test(normalized);
};

const locationBodyValidator = (fieldPrefix = 'location', required = false) => [
  body(fieldPrefix)
    .if(() => required)
    .notEmpty()
    .withMessage(`${fieldPrefix} is required`),
  body(fieldPrefix)
    .optional({ nullable: true })
    .isObject()
    .withMessage(`${fieldPrefix} must be an object with lat and lng`),
  body(`${fieldPrefix}.lat`)
    .if(body(fieldPrefix).exists())
    .isFloat({ min: -90, max: 90 })
    .withMessage(`${fieldPrefix}.lat must be between -90 and 90`),
  body(`${fieldPrefix}.lng`)
    .if(body(fieldPrefix).exists())
    .isFloat({ min: -180, max: 180 })
    .withMessage(`${fieldPrefix}.lng must be between -180 and 180`),
];

// Auth validators
const registerValidator = [
  body('name').trim().notEmpty().withMessage('Name is required').isLength({ min: 2, max: 100 }),
  body('phone')
    .optional({ nullable: true })
    .custom(isValidPhone)
    .withMessage('Valid Pakistani or E.164 phone number is required'),
  body('email').optional({ nullable: true, checkFalsy: true }).isEmail().withMessage('Invalid email address'),
  body('address').optional({ nullable: true }).isString().isLength({ max: 500 }),
  body('role')
    .optional()
    .isIn([ROLES.CUSTOMER, ROLES.VENDOR])
    .withMessage('Role during self-registration must be customer or vendor'),
  body('fcmToken').optional({ nullable: true }).isString().trim(),
  ...locationBodyValidator('location', false),
  validateRequest,
];

const loginVerifyValidator = [
  body('fcmToken').optional({ nullable: true }).isString().trim(),
  validateRequest,
];

const updateProfileValidator = [
  body('name').optional().trim().isLength({ min: 2, max: 100 }).withMessage('Name must be 2-100 chars'),
  body('phone').optional({ nullable: true }).custom(isValidPhone).withMessage('Invalid phone number'),
  body('email').optional({ nullable: true, checkFalsy: true }).isEmail().withMessage('Invalid email address'),
  body('address').optional({ nullable: true }).isString().isLength({ max: 500 }),
  ...locationBodyValidator('location', false),
  validateRequest,
];

const fcmTokenValidator = [
  body('fcmToken').trim().notEmpty().withMessage('fcmToken is required'),
  validateRequest,
];

// Customer validators
const nearbyVendorsValidator = [
  query('lat').isFloat({ min: -90, max: 90 }).withMessage('Valid query param lat (-90 to 90) is required'),
  query('lng').isFloat({ min: -180, max: 180 }).withMessage('Valid query param lng (-180 to 180) is required'),
  query('radius').optional().isFloat({ min: 0.5, max: 50 }).withMessage('radius must be between 0.5 and 50 km'),
  query('shopType').optional().isIn(SHOP_TYPES).withMessage(`shopType must be one of: ${SHOP_TYPES.join(', ')}`),
  query('vendorModel').optional().isIn(Object.values(VENDOR_MODELS)),
  query('page').optional().isInt({ min: 1 }),
  query('limit').optional().isInt({ min: 1, max: 100 }),
  validateRequest,
];

// Vendor validators
const createVendorValidator = [
  body('ownerName').trim().notEmpty().withMessage('ownerName is required').isLength({ min: 2, max: 100 }),
  body('shopName').trim().notEmpty().withMessage('shopName is required').isLength({ min: 2, max: 120 }),
  body('shopType')
    .trim()
    .isIn(SHOP_TYPES)
    .withMessage(`shopType must be one of: ${SHOP_TYPES.join(', ')}`),
  body('phone').notEmpty().custom(isValidPhone).withMessage('Valid vendor phone number is required'),
  body('address').trim().notEmpty().withMessage('Shop address is required').isLength({ max: 500 }),
  body('description').optional({ nullable: true }).isString().isLength({ max: 1000 }),
  body('coverImage').optional({ nullable: true }).isString(),
  body('logo').optional({ nullable: true }).isString(),
  body('deliveryRadius')
    .optional()
    .isFloat({ min: 0.5, max: 50 })
    .withMessage('deliveryRadius must be between 0.5 and 50 km'),
  body('operatingHours').optional().isObject().withMessage('operatingHours must be an object'),
  ...locationBodyValidator('location', true),
  validateRequest,
];

const updateVendorValidator = [
  body('ownerName').optional().trim().isLength({ min: 2, max: 100 }),
  body('shopName').optional().trim().isLength({ min: 2, max: 120 }),
  body('shopType').optional().isIn(SHOP_TYPES),
  body('phone').optional().custom(isValidPhone).withMessage('Valid vendor phone number is required'),
  body('address').optional().trim().isLength({ min: 3, max: 500 }),
  body('description').optional({ nullable: true }).isString().isLength({ max: 1000 }),
  body('coverImage').optional({ nullable: true }).isString(),
  body('logo').optional({ nullable: true }).isString(),
  body('deliveryRadius').optional().isFloat({ min: 0.5, max: 50 }),
  body('operatingHours').optional().isObject(),
  body('isOpen').optional().isBoolean(),
  ...locationBodyValidator('location', false),
  validateRequest,
];

// Product validators
const createProductValidator = [
  body('name').trim().notEmpty().withMessage('Product name is required').isLength({ min: 1, max: 150 }),
  body('description').optional({ nullable: true }).isString().isLength({ max: 1000 }),
  body('price').isFloat({ min: 0.01 }).withMessage('Price must be greater than 0'),
  body('unit')
    .trim()
    .isIn(PRODUCT_UNITS)
    .withMessage(`unit must be one of: ${PRODUCT_UNITS.join(', ')}`),
  body('category').trim().notEmpty().withMessage('category is required'),
  body('image').optional({ nullable: true }).isString(),
  body('inStock').optional().isBoolean(),
  body('stockQuantity').optional().isInt({ min: 0 }).withMessage('stockQuantity must be >= 0'),
  body('vendorId').optional().isString().trim(),
  validateRequest,
];

const updateProductValidator = [
  param('id').trim().notEmpty().withMessage('Product ID is required'),
  body('name').optional().trim().isLength({ min: 1, max: 150 }),
  body('description').optional({ nullable: true }).isString().isLength({ max: 1000 }),
  body('price').optional().isFloat({ min: 0.01 }).withMessage('Price must be greater than 0'),
  body('unit').optional().isIn(PRODUCT_UNITS),
  body('category').optional().trim().notEmpty(),
  body('image').optional({ nullable: true }).isString(),
  body('inStock').optional().isBoolean(),
  body('stockQuantity').optional().isInt({ min: 0 }),
  body('isActive').optional().isBoolean(),
  validateRequest,
];

const updateStockValidator = [
  param('id').trim().notEmpty(),
  body('inStock').optional().isBoolean(),
  body('stockQuantity').optional().isInt({ min: 0 }),
  validateRequest,
];

// Order validators
const createOrderValidator = [
  body('vendorId').trim().notEmpty().withMessage('vendorId is required'),
  body('items').isArray({ min: 1 }).withMessage('Order must contain at least one item'),
  body('items.*.productId').trim().notEmpty().withMessage('Each item must include productId'),
  body('items.*.quantity')
    .isInt({ min: 1, max: 500 })
    .withMessage('Each item quantity must be an integer between 1 and 500'),
  body('paymentMethod')
    .trim()
    .isIn(PAYMENT_METHOD_LIST)
    .withMessage(`paymentMethod must be one of: ${PAYMENT_METHOD_LIST.join(', ')}`),
  body('deliveryAddress').trim().notEmpty().withMessage('deliveryAddress is required').isLength({ max: 500 }),
  body('notes').optional({ nullable: true }).isString().isLength({ max: 500 }),
  ...locationBodyValidator('customerLocation', false),
  validateRequest,
];

const updateOrderStatusValidator = [
  param('id').trim().notEmpty().withMessage('Order ID is required'),
  body('status')
    .trim()
    .isIn(ORDER_STATUS_LIST)
    .withMessage(`status must be one of: ${ORDER_STATUS_LIST.join(', ')}`),
  body('reason').optional({ nullable: true }).isString().isLength({ max: 500 }),
  validateRequest,
];

const cancelOrderValidator = [
  param('id').trim().notEmpty().withMessage('Order ID is required'),
  body('reason').optional({ nullable: true }).isString().isLength({ max: 500 }),
  validateRequest,
];

// Payment validators
const initiatePaymentValidator = [
  body('orderId').trim().notEmpty().withMessage('orderId is required'),
  body('paymentMethod')
    .optional()
    .isIn(PAYMENT_METHOD_LIST)
    .withMessage(`paymentMethod must be one of: ${PAYMENT_METHOD_LIST.join(', ')}`),
  body('customerPhone').optional({ nullable: true }).custom(isValidPhone).withMessage('Invalid customerPhone'),
  body('cnicLast6')
    .optional({ nullable: true })
    .matches(/^\d{6}$/)
    .withMessage('cnicLast6 must be 6 digits'),
  validateRequest,
];

// Admin validators
const onboardVendorValidator = [
  body('uid').optional().isString().trim(),
  body('ownerName').trim().notEmpty().withMessage('ownerName is required'),
  body('shopName').trim().notEmpty().withMessage('shopName is required'),
  body('shopType').trim().isIn(SHOP_TYPES).withMessage(`shopType must be one of: ${SHOP_TYPES.join(', ')}`),
  body('phone').notEmpty().custom(isValidPhone).withMessage('Valid vendor phone is required'),
  body('email').optional({ nullable: true, checkFalsy: true }).isEmail(),
  body('address').trim().notEmpty().withMessage('address is required'),
  body('vendorModel')
    .isIn(Object.values(VENDOR_MODELS))
    .withMessage(`vendorModel must be 'self-service' or 'managed'`),
  body('managementFee').optional().isFloat({ min: 0, max: 50 }),
  body('deliveryRadius').optional().isFloat({ min: 0.5, max: 50 }),
  ...locationBodyValidator('location', true),
  validateRequest,
];

const updateVendorModelValidator = [
  param('id').trim().notEmpty(),
  body('vendorModel').isIn(Object.values(VENDOR_MODELS)),
  body('managementFee').optional().isFloat({ min: 0, max: 50 }),
  validateRequest,
];

const categoryValidator = [
  body('name').trim().notEmpty().withMessage('Category name is required').isLength({ max: 100 }),
  body('icon').optional({ nullable: true }).isString().isLength({ max: 50 }),
  body('description').optional({ nullable: true }).isString().isLength({ max: 500 }),
  body('sortOrder').optional().isInt({ min: 0 }),
  body('isActive').optional().isBoolean(),
  validateRequest,
];

const relayOverrideValidator = [
  param('id').trim().notEmpty(),
  body('action')
    .isIn(['confirm', 'reject', 'retry_whatsapp', 'retry_call'])
    .withMessage('action must be confirm, reject, retry_whatsapp, or retry_call'),
  body('notes').optional({ nullable: true }).isString().isLength({ max: 500 }),
  validateRequest,
];

// Review validators
const createReviewValidator = [
  body('orderId').trim().notEmpty().withMessage('orderId is required'),
  body('rating').isInt({ min: 1, max: 5 }).withMessage('rating must be an integer between 1 and 5'),
  body('comment').optional({ nullable: true }).isString().trim().isLength({ max: 1000 }),
  validateRequest,
];

const updateReviewValidator = [
  param('id').trim().notEmpty(),
  body('rating').optional().isInt({ min: 1, max: 5 }).withMessage('rating must be an integer between 1 and 5'),
  body('comment').optional({ nullable: true }).isString().trim().isLength({ max: 1000 }),
  validateRequest,
];

module.exports = {
  validateRequest,
  isValidPhone,
  registerValidator,
  loginVerifyValidator,
  updateProfileValidator,
  fcmTokenValidator,
  nearbyVendorsValidator,
  createVendorValidator,
  updateVendorValidator,
  createProductValidator,
  updateProductValidator,
  updateStockValidator,
  createOrderValidator,
  updateOrderStatusValidator,
  cancelOrderValidator,
  initiatePaymentValidator,
  onboardVendorValidator,
  updateVendorModelValidator,
  categoryValidator,
  relayOverrideValidator,
  createReviewValidator,
  updateReviewValidator,
};
