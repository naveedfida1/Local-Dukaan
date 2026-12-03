const { v4: uuidv4 } = require('uuid');
const { auth } = require('../config/firebase');
const {
  DEFAULT_MANAGEMENT_FEE_PERCENT,
  HTTP_STATUS,
  ORDER_STATUS,
  ROLES,
  VENDOR_MODELS,
} = require('../utils/constants');
const {
  buildSuccessResponse,
  normalizePhoneNumber,
  paginateArray,
  parsePagination,
  roundCurrency,
} = require('../utils/helpers');
const { AppError, asyncHandler } = require('../middleware/errorHandler');
const UserModel = require('../models/User');
const VendorModel = require('../models/Vendor');
const ProductModel = require('../models/Product');
const CategoryModel = require('../models/Category');
const OrderModel = require('../models/Order');
const vendorRelayService = require('../services/vendorRelay.service');

/**
 * GET /api/admin/dashboard
 */
const getDashboard = asyncHandler(async (_req, res) => {
  const [users, vendors, orders, openAlerts] = await Promise.all([
    UserModel.findAll(),
    VendorModel.findAll(),
    OrderModel.findAll(),
    vendorRelayService.getAdminAlerts({ resolved: false }),
  ]);

  const selfServiceCount = vendors.filter((v) => v.vendorModel === VENDOR_MODELS.SELF_SERVICE).length;
  const managedCount = vendors.filter((v) => v.vendorModel === VENDOR_MODELS.MANAGED).length;
  const activeVendors = vendors.filter((v) => v.isActive).length;

  let totalGmv = 0;
  let totalCommission = 0;
  const ordersByStatus = {};

  for (const order of orders) {
    ordersByStatus[order.status] = (ordersByStatus[order.status] || 0) + 1;
    if (order.status === ORDER_STATUS.DELIVERED) {
      totalGmv += Number(order.totalAmount || 0);
      totalCommission += Number(order.managementFee || 0);
    }
  }

  return buildSuccessResponse(res, {
    message: 'Admin dashboard metrics retrieved',
    data: {
      summary: {
        totalUsers: users.length,
        totalCustomers: users.filter((u) => u.role === ROLES.CUSTOMER).length,
        totalVendors: vendors.length,
        activeVendors,
        selfServiceVendors: selfServiceCount,
        managedVendors: managedCount,
        totalOrders: orders.length,
        ordersByStatus,
        deliveredGmv: roundCurrency(totalGmv),
        managementCommission: roundCurrency(totalCommission),
        unresolvedRelayAlerts: openAlerts.length,
      },
      recentOrders: orders.slice(0, 10),
      pendingAlerts: openAlerts.slice(0, 10),
    },
  });
});

/**
 * GET /api/admin/vendors
 */
const listVendors = asyncHandler(async (req, res) => {
  const { shopType, vendorModel, search } = req.query;
  const isActive =
    req.query.isActive !== undefined ? req.query.isActive === 'true' : undefined;
  const { page, limit } = parsePagination(req.query);

  const vendors = await VendorModel.findAll({ shopType, vendorModel, isActive, search });
  const { items, pagination } = paginateArray(vendors, page, limit);

  return buildSuccessResponse(res, {
    message: 'All vendors retrieved',
    data: items,
    meta: { pagination },
  });
});

/**
 * POST /api/admin/vendors
 * Admin onboards a new self-service or managed vendor (supporting illiterate vendors without app login).
 */
const onboardVendor = asyncHandler(async (req, res) => {
  const phone = normalizePhoneNumber(req.body.phone);
  let uid = req.body.uid;

  if (!uid) {
    // Check if Firebase Auth account already exists for phone, otherwise generate managed UID
    try {
      const existingAuthUser = await auth.getUserByPhoneNumber(phone);
      uid = existingAuthUser.uid;
    } catch (_err) {
      uid = `vendor_${uuidv4().replace(/-/g, '').slice(0, 20)}`;
    }
  }

  const vendorModel = req.body.vendorModel || VENDOR_MODELS.MANAGED;
  const managementFee =
    req.body.managementFee !== undefined
      ? Number(req.body.managementFee)
      : vendorModel === VENDOR_MODELS.MANAGED
        ? DEFAULT_MANAGEMENT_FEE_PERCENT
        : 0;

  const user = await UserModel.createOrUpsert({
    uid,
    name: req.body.ownerName,
    phone,
    email: req.body.email || null,
    address: req.body.address,
    location: req.body.location,
    role: ROLES.VENDOR,
  });

  const vendor = await VendorModel.create({
    uid,
    ownerName: req.body.ownerName,
    shopName: req.body.shopName,
    shopType: req.body.shopType,
    phone,
    address: req.body.address,
    location: req.body.location,
    description: req.body.description || '',
    vendorModel,
    managementFee,
    deliveryRadius: req.body.deliveryRadius,
    operatingHours: req.body.operatingHours,
    isVerified: true,
    isActive: true,
  });

  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.CREATED,
    message: `Vendor onboarded as '${vendorModel}' successfully`,
    data: { user, vendor },
  });
});

/**
 * PATCH /api/admin/vendors/:id/model
 */
const updateVendorModel = asyncHandler(async (req, res) => {
  const { vendorModel, managementFee } = req.body;
  const fee =
    managementFee !== undefined
      ? Number(managementFee)
      : vendorModel === VENDOR_MODELS.MANAGED
        ? DEFAULT_MANAGEMENT_FEE_PERCENT
        : 0;

  const vendor = await VendorModel.updateById(req.params.id, {
    vendorModel,
    managementFee: fee,
  });

  return buildSuccessResponse(res, {
    message: `Vendor model updated to '${vendorModel}'`,
    data: vendor,
  });
});

/**
 * PATCH /api/admin/vendors/:id/status
 */
const updateVendorStatus = asyncHandler(async (req, res) => {
  const updates = {};
  if (req.body.isActive !== undefined) updates.isActive = Boolean(req.body.isActive);
  if (req.body.isVerified !== undefined) updates.isVerified = Boolean(req.body.isVerified);
  if (req.body.isOpen !== undefined) updates.isOpen = Boolean(req.body.isOpen);

  if (Object.keys(updates).length === 0) {
    throw new AppError('Provide isActive, isVerified, or isOpen', HTTP_STATUS.BAD_REQUEST, 'EMPTY_UPDATE');
  }

  const vendor = await VendorModel.updateById(req.params.id, updates);
  return buildSuccessResponse(res, {
    message: 'Vendor status updated',
    data: vendor,
  });
});

/**
 * POST /api/admin/vendors/:id/products
 * Admin creates a product on behalf of a managed vendor.
 */
const createVendorProduct = asyncHandler(async (req, res) => {
  const vendor = await VendorModel.findById(req.params.id);
  if (!vendor) {
    throw new AppError('Vendor not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  const product = await ProductModel.create({
    ...req.body,
    vendorId: vendor.uid,
  });

  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.CREATED,
    message: `Product added for ${vendor.shopName}`,
    data: product,
  });
});

/**
 * PUT /api/admin/vendors/:id/products/:productId
 */
const updateVendorProduct = asyncHandler(async (req, res) => {
  const existing = await ProductModel.findById(req.params.productId);
  if (!existing || existing.vendorId !== req.params.id) {
    throw new AppError('Product not found for this vendor', HTTP_STATUS.NOT_FOUND, 'PRODUCT_NOT_FOUND');
  }

  const updated = await ProductModel.updateById(req.params.productId, req.body);
  return buildSuccessResponse(res, {
    message: 'Vendor product updated by admin',
    data: updated,
  });
});

/**
 * GET /api/admin/orders
 */
const listOrders = asyncHandler(async (req, res) => {
  const { status, vendorModel, relayStatus, paymentStatus, vendorId, customerId, startDate, endDate } =
    req.query;
  const { page, limit } = parsePagination(req.query);

  const orders = await OrderModel.findAll({
    status,
    vendorModel,
    relayStatus,
    paymentStatus,
    vendorId,
    customerId,
    startDate,
    endDate,
  });

  const { items, pagination } = paginateArray(orders, page, limit);
  return buildSuccessResponse(res, {
    message: 'Admin orders retrieved',
    data: items,
    meta: { pagination },
  });
});

/**
 * PATCH /api/admin/orders/:id/relay
 * Admin overrides or retries Zero-Tech Vendor Relay for a managed vendor order.
 */
const overrideOrderRelay = asyncHandler(async (req, res) => {
  const { action, notes } = req.body;
  const order = await OrderModel.findById(req.params.id);
  if (!order) {
    throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
  }

  const vendor = await VendorModel.findById(order.vendorId);

  if (action === 'confirm' || action === 'reject') {
    const result = await vendorRelayService.handleVendorRelayResponse({
      orderId: order.id,
      decision: action,
      channel: 'admin_override',
      rawResponse: notes || `Admin ${action}ed via dashboard (${req.user.uid})`,
      reason: notes,
    });
    return buildSuccessResponse(res, {
      message: `Order ${action}ed by admin relay override`,
      data: result,
    });
  }

  if (action === 'retry_whatsapp') {
    if (!vendor) throw new AppError('Vendor not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
    const result = await vendorRelayService.triggerOrderRelay(order, vendor);
    return buildSuccessResponse(res, {
      message: 'WhatsApp relay re-triggered',
      data: result,
    });
  }

  if (action === 'retry_call') {
    const result = await vendorRelayService.escalateToVoiceCall(order.id, notes || 'Admin triggered voice call retry');
    return buildSuccessResponse(res, {
      message: 'Twilio voice call relay triggered',
      data: result,
    });
  }

  throw new AppError('Unsupported relay action', HTTP_STATUS.BAD_REQUEST, 'INVALID_ACTION');
});

/**
 * GET /api/admin/alerts
 */
const listAlerts = asyncHandler(async (req, res) => {
  const { resolved } = req.query;
  const { page, limit } = parsePagination(req.query);

  const alerts = await vendorRelayService.getAdminAlerts({ resolved });
  const { items, pagination } = paginateArray(alerts, page, limit);

  return buildSuccessResponse(res, {
    message: 'Admin alerts fetched',
    data: items,
    meta: { pagination },
  });
});

/**
 * PATCH /api/admin/alerts/:alertId/resolve
 */
const resolveAlert = asyncHandler(async (req, res) => {
  const resolved = await vendorRelayService.resolveAdminAlert(
    req.params.alertId,
    req.user.uid,
    req.body.notes
  );
  if (!resolved) {
    throw new AppError('Alert not found', HTTP_STATUS.NOT_FOUND, 'ALERT_NOT_FOUND');
  }

  return buildSuccessResponse(res, {
    message: 'Alert resolved successfully',
    data: resolved,
  });
});

/**
 * GET /api/admin/reports/revenue
 */
const getRevenueReport = asyncHandler(async (req, res) => {
  const { startDate, endDate, vendorId } = req.query;
  const orders = await OrderModel.findAll({
    status: ORDER_STATUS.DELIVERED,
    vendorId,
    startDate,
    endDate,
  });

  let totalSubtotal = 0;
  let totalDeliveryFees = 0;
  let totalManagementFees = 0;
  let totalGmv = 0;
  const byPaymentMethod = {};
  const byVendorModel = {};
  const vendorBreakdownMap = new Map();

  for (const order of orders) {
    totalSubtotal += Number(order.subtotal || 0);
    totalDeliveryFees += Number(order.deliveryFee || 0);
    totalManagementFees += Number(order.managementFee || 0);
    totalGmv += Number(order.totalAmount || 0);

    const pm = order.paymentMethod || 'cod';
    if (!byPaymentMethod[pm]) byPaymentMethod[pm] = { orders: 0, amount: 0 };
    byPaymentMethod[pm].orders += 1;
    byPaymentMethod[pm].amount = roundCurrency(byPaymentMethod[pm].amount + Number(order.totalAmount || 0));

    const vm = order.vendorModel || VENDOR_MODELS.SELF_SERVICE;
    if (!byVendorModel[vm]) byVendorModel[vm] = { orders: 0, gmv: 0, commission: 0 };
    byVendorModel[vm].orders += 1;
    byVendorModel[vm].gmv = roundCurrency(byVendorModel[vm].gmv + Number(order.totalAmount || 0));
    byVendorModel[vm].commission = roundCurrency(
      byVendorModel[vm].commission + Number(order.managementFee || 0)
    );

    const entry = vendorBreakdownMap.get(order.vendorId) || {
      vendorId: order.vendorId,
      vendorName: order.vendorName,
      vendorModel: vm,
      ordersCount: 0,
      grossSales: 0,
      managementFee: 0,
      vendorPayout: 0,
    };
    entry.ordersCount += 1;
    entry.grossSales = roundCurrency(entry.grossSales + Number(order.subtotal || 0));
    entry.managementFee = roundCurrency(entry.managementFee + Number(order.managementFee || 0));
    entry.vendorPayout = roundCurrency(entry.grossSales - entry.managementFee);
    vendorBreakdownMap.set(order.vendorId, entry);
  }

  return buildSuccessResponse(res, {
    message: 'Revenue and commission report generated',
    data: {
      period: { startDate: startDate || null, endDate: endDate || null },
      deliveredOrdersCount: orders.length,
      totals: {
        subtotal: roundCurrency(totalSubtotal),
        deliveryFees: roundCurrency(totalDeliveryFees),
        managementFees: roundCurrency(totalManagementFees),
        gmv: roundCurrency(totalGmv),
      },
      byPaymentMethod,
      byVendorModel,
      vendorBreakdown: [...vendorBreakdownMap.values()].sort((a, b) => b.grossSales - a.grossSales),
    },
  });
});

// Category Management
const listCategories = asyncHandler(async (_req, res) => {
  const categories = await CategoryModel.findAll({ includeInactive: true });
  return buildSuccessResponse(res, {
    message: 'Categories retrieved',
    data: categories,
  });
});

const createCategory = asyncHandler(async (req, res) => {
  const category = await CategoryModel.create(req.body);
  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.CREATED,
    message: 'Category created',
    data: category,
  });
});

const updateCategory = asyncHandler(async (req, res) => {
  const category = await CategoryModel.updateById(req.params.id, req.body);
  return buildSuccessResponse(res, {
    message: 'Category updated',
    data: category,
  });
});

const deleteCategory = asyncHandler(async (req, res) => {
  const result = await CategoryModel.deleteById(req.params.id);
  return buildSuccessResponse(res, {
    message: 'Category deleted',
    data: result,
  });
});

const seedCategories = asyncHandler(async (_req, res) => {
  const result = await CategoryModel.seedDefaults();
  return buildSuccessResponse(res, {
    message: `Seeded ${result.seededCount} default categories`,
    data: result,
  });
});

/**
 * GET /api/admin/users
 */
const listUsers = asyncHandler(async (req, res) => {
  const { role, search } = req.query;
  const { page, limit } = parsePagination(req.query);

  const users = await UserModel.findAll({ role, search });
  const { items, pagination } = paginateArray(users, page, limit);

  return buildSuccessResponse(res, {
    message: 'Users retrieved',
    data: items,
    meta: { pagination },
  });
});

module.exports = {
  getDashboard,
  listVendors,
  onboardVendor,
  updateVendorModel,
  updateVendorStatus,
  createVendorProduct,
  updateVendorProduct,
  listOrders,
  overrideOrderRelay,
  listAlerts,
  resolveAlert,
  getRevenueReport,
  listCategories,
  createCategory,
  updateCategory,
  deleteCategory,
  seedCategories,
  listUsers,
};
