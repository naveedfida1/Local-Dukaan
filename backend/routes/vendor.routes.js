const express = require('express');
const vendorController = require('../controllers/vendor.controller');
const { optionalAuth, requireVendor, verifyToken } = require('../middleware/auth');
const { createVendorValidator, updateVendorValidator } = require('../utils/validators');

const router = express.Router();

// Self-service authenticated vendor routes (must precede /:id)
router.get('/me/profile', verifyToken, requireVendor, vendorController.getMyProfile);
router.put('/me/profile', verifyToken, requireVendor, updateVendorValidator, vendorController.updateMyProfile);
router.patch('/me/status', verifyToken, requireVendor, vendorController.toggleMyStatus);
router.get('/me/orders', verifyToken, requireVendor, vendorController.getMyOrders);
router.get('/me/analytics', verifyToken, requireVendor, vendorController.getMyAnalytics);

// Public and general vendor routes
router.get('/', optionalAuth, vendorController.listVendors);
router.post('/', verifyToken, createVendorValidator, vendorController.createVendor);
router.get('/:id/products', optionalAuth, vendorController.getVendorProducts);
router.get('/:id', optionalAuth, vendorController.getVendorById);

module.exports = router;
