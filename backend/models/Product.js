const { v4: uuidv4 } = require('uuid');
const { db, FieldValue } = require('../config/firebase');
const { COLLECTIONS, HTTP_STATUS, PRODUCT_UNITS } = require('../utils/constants');
const { roundCurrency, sanitizeObject, serializeDoc } = require('../utils/helpers');
const { AppError } = require('../middleware/errorHandler');

const productsCollection = () => db.collection(COLLECTIONS.PRODUCTS);

const buildProductData = (input = {}, isUpdate = false) => {
  const data = {};

  if (!isUpdate) {
    const id = input.id ? String(input.id).trim() : uuidv4();
    if (!input.vendorId) {
      throw new AppError('vendorId is required', HTTP_STATUS.BAD_REQUEST, 'MISSING_VENDOR_ID');
    }
    data.id = id;
    data.vendorId = String(input.vendorId).trim();
    data.description = input.description ? String(input.description).trim() : '';
    data.image = input.image || null;
    data.stockQuantity =
      input.stockQuantity !== undefined ? Math.max(0, Number.parseInt(input.stockQuantity, 10) || 0) : 100;
    data.inStock =
      input.inStock !== undefined ? Boolean(input.inStock) && data.stockQuantity > 0 : data.stockQuantity > 0;
    data.isActive = input.isActive !== undefined ? Boolean(input.isActive) : true;
    data.createdAt = FieldValue.serverTimestamp();
  } else {
    if (input.description !== undefined) {
      data.description = input.description ? String(input.description).trim() : '';
    }
    if (input.image !== undefined) data.image = input.image;
    if (input.isActive !== undefined) data.isActive = Boolean(input.isActive);
    if (input.stockQuantity !== undefined) {
      data.stockQuantity = Math.max(0, Number.parseInt(input.stockQuantity, 10) || 0);
      if (input.inStock === undefined) {
        data.inStock = data.stockQuantity > 0;
      }
    }
    if (input.inStock !== undefined) {
      data.inStock = Boolean(input.inStock);
    }
  }

  if (input.name !== undefined) data.name = String(input.name).trim();
  if (input.price !== undefined) {
    const price = roundCurrency(input.price);
    if (price <= 0) {
      throw new AppError('Product price must be greater than 0', HTTP_STATUS.BAD_REQUEST, 'INVALID_PRICE');
    }
    data.price = price;
  }
  if (input.unit !== undefined) {
    if (!PRODUCT_UNITS.includes(input.unit)) {
      throw new AppError(
        `Product unit must be one of: ${PRODUCT_UNITS.join(', ')}`,
        HTTP_STATUS.BAD_REQUEST,
        'INVALID_UNIT'
      );
    }
    data.unit = input.unit;
  }
  if (input.category !== undefined) data.category = String(input.category).trim();

  data.updatedAt = FieldValue.serverTimestamp();
  return sanitizeObject(data);
};

const toProductResponse = (docSnap) => {
  const product = serializeDoc(docSnap);
  if (!product) return null;
  return {
    id: product.id,
    vendorId: product.vendorId,
    name: product.name || '',
    description: product.description || '',
    price: Number(product.price || 0),
    unit: product.unit || 'piece',
    category: product.category || '',
    image: product.image || null,
    inStock: Boolean(product.inStock),
    stockQuantity: Number(product.stockQuantity ?? 0),
    isActive: product.isActive !== false,
    createdAt: product.createdAt || null,
    updatedAt: product.updatedAt || null,
  };
};

const findById = async (id) => {
  if (!id) return null;
  const snap = await productsCollection().doc(id).get();
  return toProductResponse(snap);
};

const findAll = async ({
  vendorId,
  category,
  search,
  inStock,
  isActive = true,
  minPrice,
  maxPrice,
} = {}) => {
  let query = productsCollection();
  if (vendorId) {
    query = query.where('vendorId', '==', vendorId);
  } else if (isActive !== undefined && isActive !== 'all') {
    query = query.where('isActive', '==', Boolean(isActive));
  }

  const snap = await query.get();
  let products = snap.docs.map(toProductResponse);

  if (isActive !== undefined && isActive !== 'all') {
    products = products.filter((p) => p.isActive === Boolean(isActive));
  }
  if (category) {
    const catLower = String(category).toLowerCase().trim();
    products = products.filter((p) => p.category.toLowerCase() === catLower);
  }
  if (inStock !== undefined) {
    const wantInStock = inStock === true || inStock === 'true';
    products = products.filter((p) => p.inStock === wantInStock);
  }
  if (minPrice !== undefined) {
    const min = Number(minPrice);
    if (Number.isFinite(min)) products = products.filter((p) => p.price >= min);
  }
  if (maxPrice !== undefined) {
    const max = Number(maxPrice);
    if (Number.isFinite(max)) products = products.filter((p) => p.price <= max);
  }
  if (search) {
    const q = String(search).toLowerCase().trim();
    products = products.filter(
      (p) =>
        p.name.toLowerCase().includes(q) ||
        p.description.toLowerCase().includes(q) ||
        p.category.toLowerCase().includes(q)
    );
  }

  return products.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const create = async (input) => {
  const data = buildProductData(input, false);
  const docRef = productsCollection().doc(data.id);
  await docRef.set(data);
  const created = await docRef.get();
  return toProductResponse(created);
};

const updateById = async (id, updates) => {
  const docRef = productsCollection().doc(id);
  const existing = await docRef.get();
  if (!existing.exists) {
    throw new AppError('Product not found', HTTP_STATUS.NOT_FOUND, 'PRODUCT_NOT_FOUND');
  }

  const data = buildProductData(updates, true);
  await docRef.update(data);
  const updated = await docRef.get();
  return toProductResponse(updated);
};

const deleteById = async (id, { hard = false } = {}) => {
  const docRef = productsCollection().doc(id);
  const existing = await docRef.get();
  if (!existing.exists) {
    throw new AppError('Product not found', HTTP_STATUS.NOT_FOUND, 'PRODUCT_NOT_FOUND');
  }

  if (hard) {
    await docRef.delete();
    return { id, deleted: true, hard: true };
  }

  await docRef.update({
    isActive: false,
    inStock: false,
    updatedAt: FieldValue.serverTimestamp(),
  });
  const updated = await docRef.get();
  return toProductResponse(updated);
};

module.exports = {
  COLLECTION: COLLECTIONS.PRODUCTS,
  buildProductData,
  toProductResponse,
  findById,
  findAll,
  create,
  updateById,
  deleteById,
};
