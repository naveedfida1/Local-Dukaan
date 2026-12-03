const { v4: uuidv4 } = require('uuid');
const { db, FieldValue } = require('../config/firebase');
const { COLLECTIONS, DEFAULT_CATEGORIES, HTTP_STATUS } = require('../utils/constants');
const { sanitizeObject, serializeDoc } = require('../utils/helpers');
const { AppError } = require('../middleware/errorHandler');

const categoriesCollection = () => db.collection(COLLECTIONS.CATEGORIES);

const slugify = (text) =>
  String(text || '')
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/(^-|-$)/g, '');

const buildCategoryData = (input = {}, isUpdate = false) => {
  const data = {};

  if (!isUpdate) {
    const baseId = input.id ? slugify(input.id) : slugify(input.name);
    data.id = baseId || uuidv4();
    data.icon = input.icon || '🛍️';
    data.description = input.description ? String(input.description).trim() : '';
    data.sortOrder = input.sortOrder !== undefined ? Number.parseInt(input.sortOrder, 10) || 0 : 0;
    data.isActive = input.isActive !== undefined ? Boolean(input.isActive) : true;
    data.createdAt = FieldValue.serverTimestamp();
  } else {
    if (input.icon !== undefined) data.icon = input.icon;
    if (input.description !== undefined) {
      data.description = input.description ? String(input.description).trim() : '';
    }
    if (input.sortOrder !== undefined) {
      data.sortOrder = Number.parseInt(input.sortOrder, 10) || 0;
    }
    if (input.isActive !== undefined) data.isActive = Boolean(input.isActive);
  }

  if (input.name !== undefined) data.name = String(input.name).trim();
  data.updatedAt = FieldValue.serverTimestamp();

  return sanitizeObject(data);
};

const toCategoryResponse = (docSnap) => {
  const cat = serializeDoc(docSnap);
  if (!cat) return null;
  return {
    id: cat.id,
    name: cat.name || '',
    icon: cat.icon || '🛍️',
    description: cat.description || '',
    sortOrder: Number(cat.sortOrder ?? 0),
    isActive: cat.isActive !== false,
    createdAt: cat.createdAt || null,
    updatedAt: cat.updatedAt || null,
  };
};

const findById = async (id) => {
  if (!id) return null;
  const snap = await categoriesCollection().doc(id).get();
  return toCategoryResponse(snap);
};

const findAll = async ({ includeInactive = false } = {}) => {
  const snap = await categoriesCollection().get();
  let categories = snap.docs.map(toCategoryResponse);
  if (!includeInactive) {
    categories = categories.filter((c) => c.isActive);
  }
  return categories.sort((a, b) => a.sortOrder - b.sortOrder || a.name.localeCompare(b.name));
};

const create = async (input) => {
  const data = buildCategoryData(input, false);
  const docRef = categoriesCollection().doc(data.id);
  const existing = await docRef.get();
  if (existing.exists) {
    throw new AppError(`Category '${data.id}' already exists`, HTTP_STATUS.CONFLICT, 'CATEGORY_EXISTS');
  }

  await docRef.set(data);
  const created = await docRef.get();
  return toCategoryResponse(created);
};

const updateById = async (id, updates) => {
  const docRef = categoriesCollection().doc(id);
  const existing = await docRef.get();
  if (!existing.exists) {
    throw new AppError('Category not found', HTTP_STATUS.NOT_FOUND, 'CATEGORY_NOT_FOUND');
  }

  const data = buildCategoryData(updates, true);
  await docRef.update(data);
  const updated = await docRef.get();
  return toCategoryResponse(updated);
};

const deleteById = async (id) => {
  const docRef = categoriesCollection().doc(id);
  const existing = await docRef.get();
  if (!existing.exists) {
    throw new AppError('Category not found', HTTP_STATUS.NOT_FOUND, 'CATEGORY_NOT_FOUND');
  }
  await docRef.delete();
  return { id, deleted: true };
};

const seedDefaults = async () => {
  const batch = db.batch();
  let seededCount = 0;

  for (const cat of DEFAULT_CATEGORIES) {
    const docRef = categoriesCollection().doc(cat.id);
    const snap = await docRef.get();
    if (!snap.exists) {
      batch.set(docRef, {
        ...cat,
        isActive: true,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      seededCount += 1;
    }
  }

  if (seededCount > 0) {
    await batch.commit();
  }

  return { seededCount, categories: await findAll({ includeInactive: true }) };
};

module.exports = {
  COLLECTION: COLLECTIONS.CATEGORIES,
  buildCategoryData,
  toCategoryResponse,
  findById,
  findAll,
  create,
  updateById,
  deleteById,
  seedDefaults,
};
