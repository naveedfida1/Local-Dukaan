const { v4: uuidv4 } = require('uuid');
const { db, FieldValue } = require('../config/firebase');
const { COLLECTIONS, HTTP_STATUS, ORDER_STATUS } = require('../utils/constants');
const { roundCurrency, sanitizeObject, serializeDoc } = require('../utils/helpers');
const { AppError } = require('../middleware/errorHandler');

const reviewsCollection = () => db.collection(COLLECTIONS.REVIEWS);

const buildReviewData = (input = {}, isUpdate = false) => {
  const data = {};

  if (!isUpdate) {
    data.id = input.id ? String(input.id).trim() : uuidv4();
    data.orderId = String(input.orderId).trim();
    data.customerId = String(input.customerId).trim();
    data.customerName = input.customerName ? String(input.customerName).trim() : 'Customer';
    data.vendorId = String(input.vendorId).trim();
    data.createdAt = FieldValue.serverTimestamp();
  }

  if (input.rating !== undefined) {
    const rating = Number.parseInt(input.rating, 10);
    if (!Number.isInteger(rating) || rating < 1 || rating > 5) {
      throw new AppError('Rating must be an integer between 1 and 5', HTTP_STATUS.BAD_REQUEST, 'INVALID_RATING');
    }
    data.rating = rating;
  }

  if (input.comment !== undefined) {
    data.comment = input.comment ? String(input.comment).trim() : '';
  }

  data.updatedAt = FieldValue.serverTimestamp();
  return sanitizeObject(data);
};

const toReviewResponse = (docSnap) => {
  const review = serializeDoc(docSnap);
  if (!review) return null;
  return {
    id: review.id,
    orderId: review.orderId,
    customerId: review.customerId,
    customerName: review.customerName || 'Customer',
    vendorId: review.vendorId,
    rating: Number(review.rating || 0),
    comment: review.comment || '',
    createdAt: review.createdAt || null,
    updatedAt: review.updatedAt || null,
  };
};

const findById = async (id) => {
  if (!id) return null;
  const snap = await reviewsCollection().doc(id).get();
  return toReviewResponse(snap);
};

const findByOrderId = async (orderId) => {
  if (!orderId) return null;
  const snap = await reviewsCollection().where('orderId', '==', orderId).limit(1).get();
  if (snap.empty) return null;
  return toReviewResponse(snap.docs[0]);
};

const findByVendorId = async (vendorId) => {
  const snap = await reviewsCollection().where('vendorId', '==', vendorId).get();
  const reviews = snap.docs.map(toReviewResponse);
  return reviews.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const findByCustomerId = async (customerId) => {
  const snap = await reviewsCollection().where('customerId', '==', customerId).get();
  const reviews = snap.docs.map(toReviewResponse);
  return reviews.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const createWithVendorRating = async ({ orderId, customerId, customerName, rating, comment }) => {
  const orderRef = db.collection(COLLECTIONS.ORDERS).doc(orderId);
  const existingReviewQuery = await reviewsCollection().where('orderId', '==', orderId).limit(1).get();
  if (!existingReviewQuery.empty) {
    throw new AppError('A review has already been submitted for this order', HTTP_STATUS.CONFLICT, 'REVIEW_EXISTS');
  }

  const reviewId = uuidv4();
  const reviewRef = reviewsCollection().doc(reviewId);

  await db.runTransaction(async (tx) => {
    const orderSnap = await tx.get(orderRef);
    if (!orderSnap.exists) {
      throw new AppError('Order not found', HTTP_STATUS.NOT_FOUND, 'ORDER_NOT_FOUND');
    }

    const order = orderSnap.data();
    if (order.customerId !== customerId) {
      throw new AppError('You can only review your own orders', HTTP_STATUS.FORBIDDEN, 'FORBIDDEN');
    }
    if (order.status !== ORDER_STATUS.DELIVERED) {
      throw new AppError(
        'You can only review an order after it has been delivered',
        HTTP_STATUS.BAD_REQUEST,
        'ORDER_NOT_DELIVERED'
      );
    }

    const vendorRef = db.collection(COLLECTIONS.VENDORS).doc(order.vendorId);
    const vendorSnap = await tx.get(vendorRef);
    if (!vendorSnap.exists) {
      throw new AppError('Vendor not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
    }

    const vendorData = vendorSnap.data();
    const prevTotal = Number(vendorData.totalRatings || 0);
    const prevAvg = Number(vendorData.rating || 0);
    const newTotal = prevTotal + 1;
    const newAvg = roundCurrency((prevAvg * prevTotal + Number(rating)) / newTotal);

    const reviewData = buildReviewData(
      {
        id: reviewId,
        orderId,
        customerId,
        customerName: customerName || order.customerName || 'Customer',
        vendorId: order.vendorId,
        rating,
        comment: comment || '',
      },
      false
    );

    tx.set(reviewRef, reviewData);
    tx.update(vendorRef, {
      rating: newAvg,
      totalRatings: newTotal,
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  const createdSnap = await reviewRef.get();
  return toReviewResponse(createdSnap);
};

const updateWithVendorRating = async (reviewId, { rating, comment }) => {
  const reviewRef = reviewsCollection().doc(reviewId);

  await db.runTransaction(async (tx) => {
    const reviewSnap = await tx.get(reviewRef);
    if (!reviewSnap.exists) {
      throw new AppError('Review not found', HTTP_STATUS.NOT_FOUND, 'REVIEW_NOT_FOUND');
    }

    const existing = reviewSnap.data();
    const updates = buildReviewData({ rating, comment }, true);

    if (rating !== undefined && Number(rating) !== Number(existing.rating)) {
      const vendorRef = db.collection(COLLECTIONS.VENDORS).doc(existing.vendorId);
      const vendorSnap = await tx.get(vendorRef);
      if (vendorSnap.exists) {
        const vendorData = vendorSnap.data();
        const total = Math.max(1, Number(vendorData.totalRatings || 1));
        const currentSum = Number(vendorData.rating || 0) * total;
        const newSum = currentSum - Number(existing.rating || 0) + Number(rating);
        const newAvg = roundCurrency(Math.max(0, newSum / total));

        tx.update(vendorRef, {
          rating: newAvg,
          updatedAt: FieldValue.serverTimestamp(),
        });
      }
    }

    tx.update(reviewRef, updates);
  });

  const updatedSnap = await reviewRef.get();
  return toReviewResponse(updatedSnap);
};

const deleteWithVendorRating = async (reviewId) => {
  const reviewRef = reviewsCollection().doc(reviewId);

  await db.runTransaction(async (tx) => {
    const reviewSnap = await tx.get(reviewRef);
    if (!reviewSnap.exists) {
      throw new AppError('Review not found', HTTP_STATUS.NOT_FOUND, 'REVIEW_NOT_FOUND');
    }

    const existing = reviewSnap.data();
    const vendorRef = db.collection(COLLECTIONS.VENDORS).doc(existing.vendorId);
    const vendorSnap = await tx.get(vendorRef);

    if (vendorSnap.exists) {
      const vendorData = vendorSnap.data();
      const prevTotal = Number(vendorData.totalRatings || 0);
      const newTotal = Math.max(0, prevTotal - 1);
      let newAvg = 0;

      if (newTotal > 0) {
        const currentSum = Number(vendorData.rating || 0) * prevTotal;
        newAvg = roundCurrency(Math.max(0, (currentSum - Number(existing.rating || 0)) / newTotal));
      }

      tx.update(vendorRef, {
        rating: newAvg,
        totalRatings: newTotal,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }

    tx.delete(reviewRef);
  });

  return { id: reviewId, deleted: true };
};

module.exports = {
  COLLECTION: COLLECTIONS.REVIEWS,
  buildReviewData,
  toReviewResponse,
  findById,
  findByOrderId,
  findByVendorId,
  findByCustomerId,
  createWithVendorRating,
  updateWithVendorRating,
  deleteWithVendorRating,
};
