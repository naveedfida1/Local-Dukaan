const { HTTP_STATUS, ROLES } = require('../utils/constants');
const {
  buildSuccessResponse,
  paginateArray,
  parsePagination,
  roundCurrency,
} = require('../utils/helpers');
const { AppError, asyncHandler } = require('../middleware/errorHandler');
const ReviewModel = require('../models/Review');
const VendorModel = require('../models/Vendor');
const UserModel = require('../models/User');

/**
 * POST /api/reviews
 */
const createReview = asyncHandler(async (req, res) => {
  const customerId = req.user.uid;
  const { orderId, rating, comment } = req.body;

  const user = await UserModel.findById(customerId);
  const review = await ReviewModel.createWithVendorRating({
    orderId,
    customerId,
    customerName: user?.name || req.user.name || 'Customer',
    rating,
    comment,
  });

  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.CREATED,
    message: 'Review submitted successfully',
    data: review,
  });
});

/**
 * GET /api/reviews/vendor/:vendorId
 */
const getVendorReviews = asyncHandler(async (req, res) => {
  const { vendorId } = req.params;
  const { page, limit } = parsePagination(req.query);

  const vendor = await VendorModel.findById(vendorId);
  if (!vendor) {
    throw new AppError('Vendor not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  const reviews = await ReviewModel.findByVendorId(vendorId);

  const distribution = { 5: 0, 4: 0, 3: 0, 2: 0, 1: 0 };
  let sum = 0;
  for (const r of reviews) {
    const score = Math.min(5, Math.max(1, Number(r.rating || 0)));
    distribution[score] = (distribution[score] || 0) + 1;
    sum += score;
  }

  const averageRating = reviews.length > 0 ? roundCurrency(sum / reviews.length) : vendor.rating;
  const { items, pagination } = paginateArray(reviews, page, limit);

  return buildSuccessResponse(res, {
    message: 'Vendor reviews fetched successfully',
    data: items,
    meta: {
      pagination,
      summary: {
        vendorId,
        shopName: vendor.shopName,
        averageRating,
        totalReviews: reviews.length,
        distribution,
      },
    },
  });
});

/**
 * GET /api/reviews/order/:orderId
 */
const getOrderReview = asyncHandler(async (req, res) => {
  const review = await ReviewModel.findByOrderId(req.params.orderId);
  if (!review) {
    throw new AppError('No review found for this order', HTTP_STATUS.NOT_FOUND, 'REVIEW_NOT_FOUND');
  }

  return buildSuccessResponse(res, {
    message: 'Order review fetched successfully',
    data: review,
  });
});

/**
 * GET /api/reviews/me
 */
const getMyReviews = asyncHandler(async (req, res) => {
  const { page, limit } = parsePagination(req.query);
  const reviews = await ReviewModel.findByCustomerId(req.user.uid);
  const { items, pagination } = paginateArray(reviews, page, limit);

  return buildSuccessResponse(res, {
    message: 'Customer reviews fetched successfully',
    data: items,
    meta: { pagination },
  });
});

/**
 * PUT /api/reviews/:id
 */
const updateReview = asyncHandler(async (req, res) => {
  const existing = await ReviewModel.findById(req.params.id);
  if (!existing) {
    throw new AppError('Review not found', HTTP_STATUS.NOT_FOUND, 'REVIEW_NOT_FOUND');
  }

  if (existing.customerId !== req.user.uid && req.user.role !== ROLES.ADMIN) {
    throw new AppError('You can only edit your own reviews', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  if (req.body.rating === undefined && req.body.comment === undefined) {
    throw new AppError('Provide rating or comment to update', HTTP_STATUS.BAD_REQUEST, 'EMPTY_UPDATE');
  }

  const updated = await ReviewModel.updateWithVendorRating(req.params.id, {
    rating: req.body.rating,
    comment: req.body.comment,
  });

  return buildSuccessResponse(res, {
    message: 'Review updated successfully',
    data: updated,
  });
});

/**
 * DELETE /api/reviews/:id
 */
const deleteReview = asyncHandler(async (req, res) => {
  const existing = await ReviewModel.findById(req.params.id);
  if (!existing) {
    throw new AppError('Review not found', HTTP_STATUS.NOT_FOUND, 'REVIEW_NOT_FOUND');
  }

  if (existing.customerId !== req.user.uid && req.user.role !== ROLES.ADMIN) {
    throw new AppError('You can only delete your own reviews', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
  }

  const result = await ReviewModel.deleteWithVendorRating(req.params.id);
  return buildSuccessResponse(res, {
    message: 'Review deleted successfully',
    data: result,
  });
});

module.exports = {
  createReview,
  getVendorReviews,
  getOrderReview,
  getMyReviews,
  updateReview,
  deleteReview,
};
