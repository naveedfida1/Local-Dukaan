const express = require('express');
const reviewController = require('../controllers/review.controller');
const { optionalAuth, verifyToken } = require('../middleware/auth');
const { createReviewValidator, updateReviewValidator } = require('../utils/validators');

const router = express.Router();

router.get('/me', verifyToken, reviewController.getMyReviews);
router.get('/vendor/:vendorId', optionalAuth, reviewController.getVendorReviews);
router.get('/order/:orderId', optionalAuth, reviewController.getOrderReview);

router.post('/', verifyToken, createReviewValidator, reviewController.createReview);
router.put('/:id', verifyToken, updateReviewValidator, reviewController.updateReview);
router.delete('/:id', verifyToken, reviewController.deleteReview);

module.exports = router;
