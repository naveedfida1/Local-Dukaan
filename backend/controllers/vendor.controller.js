const {
  HTTP_STATUS,
  ORDER_STATUS,
  ROLES,
  VENDOR_MODELS,
} = require('../utils/constants');
const {
  buildSuccessResponse,
  paginateArray,
  parsePagination,
  roundCurrency,
} = require('../utils/helpers');
const { AppError, asyncHandler } = require('../middleware/errorHandler');
const UserModel = require('../models/User');
const VendorModel = require('../models/Vendor');
const ProductModel = require('../models/Product');
const OrderModel = require('../models/Order');
const mapsService = require('../services/maps.service');

/**
 * GET /api/vendors
 */
const listVendors = asyncHandler(async (req, res) => {
  const { shopType, vendorModel, search, lat, lng, radius, onlyOpen } = req.query;
  const { page, limit } = parsePagination(req.query);

  let vendors = await VendorModel.findAll({
    isActive: true,
    shopType,
    vendorModel,
    search,
    onlyOpen: onlyOpen === 'true',
  });

  if (lat !== undefined && lng !== undefined) {
    vendors = mapsService.findNearbyVendors({
      lat: Number(lat),
      lng: Number(lng),
      radiusKm: Number(radius) || 10,
      vendors,
      onlyOpen: onlyOpen === 'true',
      respectVendorRadius: req.query.respectVendorRadius !== 'false',
    });
  }

  const { items, pagination } = paginateArray(vendors, page, limit);
  return buildSuccessResponse(res, {
    message: 'Vendors fetched successfully',
    data: items,
    meta: { pagination },
  });
});

/**
 * GET /api/vendors/:id
 */
const getVendorById = asyncHandler(async (req, res) => {
  const vendor = await VendorModel.findById(req.params.id);
  if (!vendor) {
    throw new AppError('Vendor not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  return buildSuccessResponse(res, {
    message: 'Vendor fetched successfully',
    data: vendor,
  });
});

/**
 * POST /api/vendors
 * Self-service vendor registration for authenticated user.
 */
const createVendor = asyncHandler(async (req, res) => {
  const uid = req.user.uid;
  const existing = await VendorModel.findById(uid);
  if (existing) {
    throw new AppError('Vendor shop already exists for this account', HTTP_STATUS.CONFLICT, 'VENDOR_EXISTS');
  }

  const vendor = await VendorModel.create({
    uid,
    ownerName: req.body.ownerName,
    shopName: req.body.shopName,
    shopType: req.body.shopType,
    phone: req.body.phone || req.user.phone,
    address: req.body.address,
    location: req.body.location,
    description: req.body.description || '',
    coverImage: req.body.coverImage || null,
    logo: req.body.logo || null,
    deliveryRadius: req.body.deliveryRadius,
    operatingHours: req.body.operatingHours,
    vendorModel: VENDOR_MODELS.SELF_SERVICE,
  });

  await UserModel.createOrUpsert({
    uid,
    name: req.body.ownerName,
    phone: vendor.phone,
    email: req.user.email,
    address: vendor.address,
    location: vendor.location,
    role: req.user.role === ROLES.ADMIN ? ROLES.ADMIN : ROLES.VENDOR,
  });

  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.CREATED,
    message: 'Vendor shop created successfully',
    data: vendor,
  });
});

/**
 * GET /api/vendors/me/profile
 */
const getMyProfile = asyncHandler(async (req, res) => {
  const vendor = await VendorModel.findById(req.user.uid);
  if (!vendor) {
    throw new AppError('Vendor profile not found for this account', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  return buildSuccessResponse(res, {
    message: 'Vendor profile fetched successfully',
    data: vendor,
  });
});

/**
 * PUT /api/vendors/me/profile
 */
const updateMyProfile = asyncHandler(async (req, res) => {
  const allowedFields = {};
  [
    'ownerName',
    'shopName',
    'shopType',
    'phone',
    'address',
    'location',
    'description',
    'coverImage',
    'logo',
    'deliveryRadius',
    'operatingHours',
    'isOpen',
  ].forEach((field) => {
    if (req.body[field] !== undefined) allowedFields[field] = req.body[field];
  });

  if (Object.keys(allowedFields).length === 0) {
    throw new AppError('No updatable fields provided', HTTP_STATUS.BAD_REQUEST, 'EMPTY_UPDATE');
  }

  const vendor = await VendorModel.updateById(req.user.uid, allowedFields);
  return buildSuccessResponse(res, {
    message: 'Vendor profile updated successfully',
    data: vendor,
  });
});

/**
 * PATCH /api/vendors/me/status
 */
const toggleMyStatus = asyncHandler(async (req, res) => {
  const existing = await VendorModel.findById(req.user.uid);
  if (!existing) {
    throw new AppError('Vendor profile not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  const nextIsOpen = req.body.isOpen !== undefined ? Boolean(req.body.isOpen) : !existing.isOpen;
  const vendor = await VendorModel.updateById(req.user.uid, { isOpen: nextIsOpen });

  return buildSuccessResponse(res, {
    message: `Shop is now ${vendor.isOpen ? 'open' : 'closed'}`,
    data: vendor,
  });
});

/**
 * GET /api/vendors/:id/products
 */
const getVendorProducts = asyncHandler(async (req, res) => {
  const vendor = await VendorModel.findById(req.params.id);
  if (!vendor) {
    throw new AppError('Vendor not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  const { category, search, inStock } = req.query;
  const { page, limit } = parsePagination(req.query);

  const products = await ProductModel.findAll({
    vendorId: req.params.id,
    category,
    search,
    inStock,
    isActive: true,
  });

  const { items, pagination } = paginateArray(products, page, limit);

  return buildSuccessResponse(res, {
    message: 'Vendor products fetched successfully',
    data: items,
    meta: { pagination, vendorName: vendor.shopName },
  });
});

/**
 * GET /api/vendors/me/orders
 */
const getMyOrders = asyncHandler(async (req, res) => {
  const { status } = req.query;
  const { page, limit } = parsePagination(req.query);

  const orders = await OrderModel.findAll({
    vendorId: req.user.uid,
    status,
  });

  const { items, pagination } = paginateArray(orders, page, limit);
  return buildSuccessResponse(res, {
    message: 'Vendor orders fetched successfully',
    data: items,
    meta: { pagination },
  });
});

/**
 * GET /api/vendors/me/analytics
 */
const getMyAnalytics = asyncHandler(async (req, res) => {
  const vendorId = req.user.uid;
  const vendor = await VendorModel.findById(vendorId);
  if (!vendor) {
    throw new AppError('Vendor profile not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  const { startDate, endDate } = req.query;
  const [orders, products] = await Promise.all([
    OrderModel.findAll({ vendorId, startDate, endDate }),
    ProductModel.findAll({ vendorId, isActive: true }),
  ]);

  const statusBreakdown = {};
  let grossRevenue = 0;
  let managementFees = 0;
  const productSalesMap = new Map();

  for (const order of orders) {
    statusBreakdown[order.status] = (statusBreakdown[order.status] || 0) + 1;

    if (order.status === ORDER_STATUS.DELIVERED) {
      grossRevenue += Number(order.subtotal || order.totalAmount || 0);
      managementFees += Number(order.managementFee || 0);

      for (const item of order.items || []) {
        const current = productSalesMap.get(item.productId) || {
          productId: item.productId,
          name: item.name,
          unitsSold: 0,
          revenue: 0,
        };
        current.unitsSold += Number(item.quantity || 0);
        current.revenue = roundCurrency(current.revenue + Number(item.subtotal || 0));
        productSalesMap.set(item.productId, current);
      }
    }
  }

  const deliveredCount = statusBreakdown[ORDER_STATUS.DELIVERED] || 0;
  const netEarnings = roundCurrency(grossRevenue - managementFees);
  const averageOrderValue = deliveredCount > 0 ? roundCurrency(grossRevenue / deliveredCount) : 0;

  const topProducts = [...productSalesMap.values()]
    .sort((a, b) => b.unitsSold - a.unitsSold)
    .slice(0, 10);

  return buildSuccessResponse(res, {
    message: 'Vendor analytics computed successfully',
    data: {
      vendorId,
      shopName: vendor.shopName,
      vendorModel: vendor.vendorModel,
      rating: vendor.rating,
      totalRatings: vendor.totalRatings,
      activeProductsCount: products.length,
      totalOrders: orders.length,
      deliveredOrders: deliveredCount,
      statusBreakdown,
      grossRevenue: roundCurrency(grossRevenue),
      managementFees: roundCurrency(managementFees),
      netEarnings,
      averageOrderValue,
      topProducts,
    },
  });
});

module.exports = {
  listVendors,
  getVendorById,
  createVendor,
  getMyProfile,
  updateMyProfile,
  toggleMyStatus,
  getVendorProducts,
  getMyOrders,
  getMyAnalytics,
};
