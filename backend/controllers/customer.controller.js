const {
  DEFAULT_CATEGORIES,
  DEFAULT_DELIVERY_RADIUS_KM,
  HTTP_STATUS,
} = require('../utils/constants');
const {
  buildSuccessResponse,
  paginateArray,
  parsePagination,
} = require('../utils/helpers');
const { AppError, asyncHandler } = require('../middleware/errorHandler');
const UserModel = require('../models/User');
const VendorModel = require('../models/Vendor');
const ProductModel = require('../models/Product');
const CategoryModel = require('../models/Category');
const OrderModel = require('../models/Order');
const ReviewModel = require('../models/Review');
const mapsService = require('../services/maps.service');
const notificationService = require('../services/notification.service');

/**
 * GET /api/customers/vendors/nearby
 * Discovers nearby active vendors using Haversine geolocation calculation.
 */
const discoverNearbyVendors = asyncHandler(async (req, res) => {
  const lat = Number(req.query.lat);
  const lng = Number(req.query.lng);
  const radiusKm = Number(req.query.radius) || DEFAULT_DELIVERY_RADIUS_KM;
  const { shopType, vendorModel, search, category, sortBy } = req.query;
  const onlyOpen = req.query.onlyOpen === 'true';
  const respectVendorRadius = req.query.respectVendorRadius !== 'false';
  const { page, limit } = parsePagination(req.query);

  const allActiveVendors = await VendorModel.findAll({
    isActive: true,
    shopType,
    vendorModel,
    search,
  });

  let nearby = mapsService.findNearbyVendors({
    lat,
    lng,
    radiusKm,
    vendors: allActiveVendors,
    shopType,
    vendorModel,
    onlyOpen,
    respectVendorRadius,
    sortBy: sortBy || 'distance',
  });

  if (category) {
    const categoryProducts = await ProductModel.findAll({ category, isActive: true, inStock: true });
    const matchingVendorIds = new Set(categoryProducts.map((p) => p.vendorId));
    nearby = nearby.filter((v) => matchingVendorIds.has(v.uid));
  }

  const { items, pagination } = paginateArray(nearby, page, limit);

  return buildSuccessResponse(res, {
    message: 'Nearby vendors fetched successfully',
    data: items,
    meta: {
      pagination,
      searchCenter: { lat, lng },
      radiusKm,
    },
  });
});

/**
 * GET /api/customers/vendors/:vendorId
 * Storefront details with active products, reviews, and optional distance from customer.
 */
const getVendorStorefront = asyncHandler(async (req, res) => {
  const { vendorId } = req.params;
  const vendor = await VendorModel.findById(vendorId);

  if (!vendor || !vendor.isActive) {
    throw new AppError('Vendor not found or inactive', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  const [products, reviews] = await Promise.all([
    ProductModel.findAll({ vendorId, isActive: true }),
    ReviewModel.findByVendorId(vendorId),
  ]);

  let distanceKm = null;
  let estimatedDeliveryMinutes = null;
  if (req.query.lat !== undefined && req.query.lng !== undefined) {
    distanceKm = mapsService.calculateHaversineDistance(
      { lat: Number(req.query.lat), lng: Number(req.query.lng) },
      vendor.location
    );
    estimatedDeliveryMinutes = mapsService.estimateDeliveryTimeMinutes(distanceKm);
  }

  return buildSuccessResponse(res, {
    message: 'Vendor storefront fetched successfully',
    data: {
      vendor: {
        ...vendor,
        ...(distanceKm !== null ? { distanceKm, estimatedDeliveryMinutes } : {}),
      },
      products,
      recentReviews: reviews.slice(0, 10),
    },
  });
});

/**
 * GET /api/customers/products/search
 * Searches products across active vendors (optionally filtered to nearby radius via Haversine).
 */
const searchProducts = asyncHandler(async (req, res) => {
  const { q, category, minPrice, maxPrice, inStockOnly } = req.query;
  const { page, limit } = parsePagination(req.query);

  const [products, vendors] = await Promise.all([
    ProductModel.findAll({
      search: q,
      category,
      minPrice,
      maxPrice,
      inStock: inStockOnly === 'true' ? true : undefined,
      isActive: true,
    }),
    VendorModel.findAll({ isActive: true }),
  ]);

  const hasCoords = req.query.lat !== undefined && req.query.lng !== undefined;
  const lat = Number(req.query.lat);
  const lng = Number(req.query.lng);
  const radiusKm = Number(req.query.radius) || DEFAULT_DELIVERY_RADIUS_KM;

  let vendorMap;
  if (hasCoords && Number.isFinite(lat) && Number.isFinite(lng)) {
    const nearbyVendors = mapsService.findNearbyVendors({
      lat,
      lng,
      radiusKm,
      vendors,
      respectVendorRadius: true,
    });
    vendorMap = new Map(nearbyVendors.map((v) => [v.uid, v]));
  } else {
    vendorMap = new Map(vendors.map((v) => [v.uid, v]));
  }

  const enriched = products
    .filter((p) => vendorMap.has(p.vendorId))
    .map((p) => {
      const vendor = vendorMap.get(p.vendorId);
      return {
        ...p,
        vendor: {
          uid: vendor.uid,
          shopName: vendor.shopName,
          shopType: vendor.shopType,
          rating: vendor.rating,
          isCurrentlyOpen: vendor.isCurrentlyOpen,
          distanceKm: vendor.distanceKm ?? null,
          estimatedDeliveryMinutes: vendor.estimatedDeliveryMinutes ?? null,
        },
      };
    });

  if (hasCoords) {
    enriched.sort((a, b) => (a.vendor.distanceKm ?? 999) - (b.vendor.distanceKm ?? 999));
  }

  const { items, pagination } = paginateArray(enriched, page, limit);

  return buildSuccessResponse(res, {
    message: 'Products searched successfully',
    data: items,
    meta: { pagination },
  });
});

/**
 * GET /api/customers/categories
 */
const getCategories = asyncHandler(async (_req, res) => {
  let categories = await CategoryModel.findAll({ includeInactive: false });
  if (categories.length === 0) {
    categories = DEFAULT_CATEGORIES.map((c) => ({ ...c, isActive: true }));
  }

  return buildSuccessResponse(res, {
    message: 'Categories fetched successfully',
    data: categories,
  });
});

/**
 * GET /api/customers/profile
 */
const getProfile = asyncHandler(async (req, res) => {
  const user = await UserModel.findById(req.user.uid);
  if (!user) {
    throw new AppError('Customer profile not found', HTTP_STATUS.NOT_FOUND, 'USER_NOT_FOUND');
  }

  return buildSuccessResponse(res, {
    message: 'Customer profile retrieved',
    data: user,
  });
});

/**
 * PUT /api/customers/profile
 */
const updateProfile = asyncHandler(async (req, res) => {
  const updates = {};
  ['name', 'phone', 'email', 'address', 'location'].forEach((field) => {
    if (req.body[field] !== undefined) updates[field] = req.body[field];
  });

  if (Object.keys(updates).length === 0) {
    throw new AppError('No profile fields provided to update', HTTP_STATUS.BAD_REQUEST, 'EMPTY_UPDATE');
  }

  const user = await UserModel.updateById(req.user.uid, updates);
  return buildSuccessResponse(res, {
    message: 'Customer profile updated',
    data: user,
  });
});

/**
 * GET /api/customers/orders
 */
const getMyOrders = asyncHandler(async (req, res) => {
  const { status } = req.query;
  const { page, limit } = parsePagination(req.query);

  const orders = await OrderModel.findAll({
    customerId: req.user.uid,
    status,
  });
  const { items, pagination } = paginateArray(orders, page, limit);

  return buildSuccessResponse(res, {
    message: 'Customer orders retrieved',
    data: items,
    meta: { pagination },
  });
});

/**
 * GET /api/customers/notifications
 */
const getNotifications = asyncHandler(async (req, res) => {
  const { page, limit } = parsePagination(req.query);
  const notifications = await notificationService.getUserNotifications(req.user.uid);
  const { items, pagination } = paginateArray(notifications, page, limit);

  return buildSuccessResponse(res, {
    message: 'Notifications retrieved',
    data: items,
    meta: { pagination },
  });
});

module.exports = {
  discoverNearbyVendors,
  getVendorStorefront,
  searchProducts,
  getCategories,
  getProfile,
  updateProfile,
  getMyOrders,
  getNotifications,
};
