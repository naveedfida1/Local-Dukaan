const { DEFAULT_CATEGORIES, HTTP_STATUS, ROLES } = require('../utils/constants');
const {
  buildSuccessResponse,
  paginateArray,
  parsePagination,
} = require('../utils/helpers');
const { AppError, asyncHandler } = require('../middleware/errorHandler');
const ProductModel = require('../models/Product');
const VendorModel = require('../models/Vendor');
const CategoryModel = require('../models/Category');

/**
 * GET /api/products
 */
const listProducts = asyncHandler(async (req, res) => {
  const { vendorId, category, search, inStock, minPrice, maxPrice } = req.query;
  const { page, limit } = parsePagination(req.query);

  const products = await ProductModel.findAll({
    vendorId,
    category,
    search,
    inStock,
    minPrice,
    maxPrice,
    isActive: true,
  });

  const { items, pagination } = paginateArray(products, page, limit);
  return buildSuccessResponse(res, {
    message: 'Products fetched successfully',
    data: items,
    meta: { pagination },
  });
});

/**
 * GET /api/products/categories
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
 * GET /api/products/:id
 */
const getProductById = asyncHandler(async (req, res) => {
  const product = await ProductModel.findById(req.params.id);
  if (!product || !product.isActive) {
    throw new AppError('Product not found', HTTP_STATUS.NOT_FOUND, 'PRODUCT_NOT_FOUND');
  }

  const vendor = await VendorModel.findById(product.vendorId);
  return buildSuccessResponse(res, {
    message: 'Product fetched successfully',
    data: {
      ...product,
      vendor: vendor
        ? {
            uid: vendor.uid,
            shopName: vendor.shopName,
            shopType: vendor.shopType,
            rating: vendor.rating,
            isCurrentlyOpen: vendor.isCurrentlyOpen,
          }
        : null,
    },
  });
});

/**
 * POST /api/products
 */
const createProduct = asyncHandler(async (req, res) => {
  const isAdmin = req.user.role === ROLES.ADMIN;
  const targetVendorId = isAdmin && req.body.vendorId ? req.body.vendorId : req.user.uid;

  const vendor = await VendorModel.findById(targetVendorId);
  if (!vendor) {
    throw new AppError('Vendor shop not found for product creation', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  const product = await ProductModel.create({
    ...req.body,
    vendorId: targetVendorId,
  });

  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.CREATED,
    message: 'Product created successfully',
    data: product,
  });
});

/**
 * PUT /api/products/:id
 */
const updateProduct = asyncHandler(async (req, res) => {
  const existing = await ProductModel.findById(req.params.id);
  if (!existing) {
    throw new AppError('Product not found', HTTP_STATUS.NOT_FOUND, 'PRODUCT_NOT_FOUND');
  }

  if (existing.vendorId !== req.user.uid && req.user.role !== ROLES.ADMIN) {
    throw new AppError('You do not have permission to update this product', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  const allowedUpdates = {};
  ['name', 'description', 'price', 'unit', 'category', 'image', 'inStock', 'stockQuantity', 'isActive'].forEach(
    (field) => {
      if (req.body[field] !== undefined) allowedUpdates[field] = req.body[field];
    }
  );

  const updated = await ProductModel.updateById(req.params.id, allowedUpdates);
  return buildSuccessResponse(res, {
    message: 'Product updated successfully',
    data: updated,
  });
});

/**
 * PATCH /api/products/:id/stock
 */
const updateStock = asyncHandler(async (req, res) => {
  const existing = await ProductModel.findById(req.params.id);
  if (!existing) {
    throw new AppError('Product not found', HTTP_STATUS.NOT_FOUND, 'PRODUCT_NOT_FOUND');
  }

  if (existing.vendorId !== req.user.uid && req.user.role !== ROLES.ADMIN) {
    throw new AppError('You do not have permission to update stock for this product', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  const updates = {};
  if (req.body.stockQuantity !== undefined) updates.stockQuantity = req.body.stockQuantity;
  if (req.body.inStock !== undefined) updates.inStock = req.body.inStock;

  if (Object.keys(updates).length === 0) {
    throw new AppError('Provide stockQuantity or inStock', HTTP_STATUS.BAD_REQUEST, 'EMPTY_UPDATE');
  }

  const updated = await ProductModel.updateById(req.params.id, updates);
  return buildSuccessResponse(res, {
    message: 'Product stock updated successfully',
    data: updated,
  });
});

/**
 * DELETE /api/products/:id
 */
const deleteProduct = asyncHandler(async (req, res) => {
  const existing = await ProductModel.findById(req.params.id);
  if (!existing) {
    throw new AppError('Product not found', HTTP_STATUS.NOT_FOUND, 'PRODUCT_NOT_FOUND');
  }

  if (existing.vendorId !== req.user.uid && req.user.role !== ROLES.ADMIN) {
    throw new AppError('You do not have permission to delete this product', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  const hard = req.query.hard === 'true' && req.user.role === ROLES.ADMIN;
  const result = await ProductModel.deleteById(req.params.id, { hard });

  return buildSuccessResponse(res, {
    message: hard ? 'Product permanently deleted' : 'Product deactivated successfully',
    data: result,
  });
});

module.exports = {
  listProducts,
  getCategories,
  getProductById,
  createProduct,
  updateProduct,
  updateStock,
  deleteProduct,
};
