const express = require('express');
const adminController = require('../controllers/admin.controller');
const { requireAdmin, verifyToken } = require('../middleware/auth');
const { strictLimiter } = require('../middleware/rateLimiter');
const {
  categoryValidator,
  createProductValidator,
  onboardVendorValidator,
  relayOverrideValidator,
  updateVendorModelValidator,
} = require('../utils/validators');

const router = express.Router();

router.use(verifyToken, requireAdmin);

router.get('/dashboard', adminController.getDashboard);

// Vendor onboarding, model assignment & managed inventory
router.get('/vendors', adminController.listVendors);
router.post('/vendors', onboardVendorValidator, adminController.onboardVendor);
router.patch('/vendors/:id/model', updateVendorModelValidator, adminController.updateVendorModel);
router.patch('/vendors/:id/status', adminController.updateVendorStatus);
router.post('/vendors/:id/products', createProductValidator, adminController.createVendorProduct);
router.put('/vendors/:id/products/:productId', adminController.updateVendorProduct);

// Orders & Zero-Tech Relay management
router.get('/orders', adminController.listOrders);
router.patch('/orders/:id/relay', strictLimiter, relayOverrideValidator, adminController.overrideOrderRelay);

// Relay Alerts
router.get('/alerts', adminController.listAlerts);
router.patch('/alerts/:alertId/resolve', adminController.resolveAlert);

// Revenue & Commission Reports
router.get('/reports/revenue', adminController.getRevenueReport);

// Categories Management
router.get('/categories', adminController.listCategories);
router.post('/categories', categoryValidator, adminController.createCategory);
router.post('/categories/seed', adminController.seedCategories);
router.put('/categories/:id', adminController.updateCategory);
router.delete('/categories/:id', adminController.deleteCategory);

// Users Management
router.get('/users', adminController.listUsers);

module.exports = router;
