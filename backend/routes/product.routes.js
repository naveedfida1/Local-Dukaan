const express = require('express');
const productController = require('../controllers/product.controller');
const { optionalAuth, requireVendor, verifyToken } = require('../middleware/auth');
const {
  createProductValidator,
  updateProductValidator,
  updateStockValidator,
} = require('../utils/validators');

const router = express.Router();

router.get('/categories', productController.getCategories);
router.get('/', optionalAuth, productController.listProducts);
router.get('/:id', optionalAuth, productController.getProductById);

router.post('/', verifyToken, requireVendor, createProductValidator, productController.createProduct);
router.put('/:id', verifyToken, requireVendor, updateProductValidator, productController.updateProduct);
router.patch('/:id/stock', verifyToken, requireVendor, updateStockValidator, productController.updateStock);
router.delete('/:id', verifyToken, requireVendor, productController.deleteProduct);

module.exports = router;
