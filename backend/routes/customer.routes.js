const express = require('express');
const customerController = require('../controllers/customer.controller');
const { optionalAuth, verifyToken } = require('../middleware/auth');
const { nearbyVendorsValidator, updateProfileValidator } = require('../utils/validators');

const router = express.Router();

// Public / optional-auth discovery endpoints
router.get('/vendors/nearby', optionalAuth, nearbyVendorsValidator, customerController.discoverNearbyVendors);
router.get('/vendors/:vendorId', optionalAuth, customerController.getVendorStorefront);
router.get('/products/search', optionalAuth, customerController.searchProducts);
router.get('/categories', customerController.getCategories);

// Authenticated customer endpoints
router.get('/profile', verifyToken, customerController.getProfile);
router.put('/profile', verifyToken, updateProfileValidator, customerController.updateProfile);
router.get('/orders', verifyToken, customerController.getMyOrders);
router.get('/notifications', verifyToken, customerController.getNotifications);

module.exports = router;
