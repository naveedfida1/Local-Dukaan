const { db, FieldValue } = require('../config/firebase');
const {
  COLLECTIONS,
  DEFAULT_DELIVERY_RADIUS_KM,
  DEFAULT_MANAGEMENT_FEE_PERCENT,
  HTTP_STATUS,
  SHOP_TYPES,
  VENDOR_MODELS,
} = require('../utils/constants');
const {
  isVendorCurrentlyOpen,
  normalizeLocation,
  normalizePhoneNumber,
  roundCurrency,
  sanitizeObject,
  serializeDoc,
} = require('../utils/helpers');
const { AppError } = require('../middleware/errorHandler');

const vendorsCollection = () => db.collection(COLLECTIONS.VENDORS);

const DEFAULT_OPERATING_HOURS = {
  open: '08:00',
  close: '22:00',
  days: ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'],
};

const buildVendorData = (input = {}, isUpdate = false) => {
  const data = {};

  if (!isUpdate) {
    if (!input.uid) {
      throw new AppError('Vendor uid is required', HTTP_STATUS.BAD_REQUEST, 'MISSING_VENDOR_UID');
    }
    data.uid = String(input.uid).trim();
    data.rating = 0;
    data.totalRatings = 0;
    data.totalOrders = 0;
    data.isActive = input.isActive !== undefined ? Boolean(input.isActive) : true;
    data.isOpen = input.isOpen !== undefined ? Boolean(input.isOpen) : true;
    data.isVerified = input.isVerified !== undefined ? Boolean(input.isVerified) : false;
    data.vendorModel = Object.values(VENDOR_MODELS).includes(input.vendorModel)
      ? input.vendorModel
      : VENDOR_MODELS.SELF_SERVICE;
    data.managementFee =
      input.managementFee !== undefined
        ? roundCurrency(input.managementFee)
        : data.vendorModel === VENDOR_MODELS.MANAGED
          ? DEFAULT_MANAGEMENT_FEE_PERCENT
          : 0;
    data.deliveryRadius =
      input.deliveryRadius !== undefined ? Number(input.deliveryRadius) : DEFAULT_DELIVERY_RADIUS_KM;
    data.operatingHours = input.operatingHours || DEFAULT_OPERATING_HOURS;
    data.coverImage = input.coverImage || null;
    data.logo = input.logo || null;
    data.description = input.description ? String(input.description).trim() : '';
    data.createdAt = FieldValue.serverTimestamp();
  } else {
    if (input.vendorModel !== undefined) {
      if (!Object.values(VENDOR_MODELS).includes(input.vendorModel)) {
        throw new AppError('Invalid vendorModel', HTTP_STATUS.BAD_REQUEST, 'INVALID_VENDOR_MODEL');
      }
      data.vendorModel = input.vendorModel;
    }
    if (input.managementFee !== undefined) {
      data.managementFee = roundCurrency(input.managementFee);
    }
    if (input.deliveryRadius !== undefined) {
      data.deliveryRadius = Number(input.deliveryRadius);
    }
    if (input.operatingHours !== undefined) data.operatingHours = input.operatingHours;
    if (input.isActive !== undefined) data.isActive = Boolean(input.isActive);
    if (input.isOpen !== undefined) data.isOpen = Boolean(input.isOpen);
    if (input.isVerified !== undefined) data.isVerified = Boolean(input.isVerified);
    if (input.coverImage !== undefined) data.coverImage = input.coverImage;
    if (input.logo !== undefined) data.logo = input.logo;
    if (input.description !== undefined) {
      data.description = input.description ? String(input.description).trim() : '';
    }
  }

  if (input.ownerName !== undefined) data.ownerName = String(input.ownerName).trim();
  if (input.shopName !== undefined) data.shopName = String(input.shopName).trim();
  if (input.shopType !== undefined) {
    if (!SHOP_TYPES.includes(input.shopType)) {
      throw new AppError(
        `shopType must be one of: ${SHOP_TYPES.join(', ')}`,
        HTTP_STATUS.BAD_REQUEST,
        'INVALID_SHOP_TYPE'
      );
    }
    data.shopType = input.shopType;
  }
  if (input.phone !== undefined) data.phone = normalizePhoneNumber(String(input.phone));
  if (input.address !== undefined) data.address = String(input.address).trim();
  if (input.location !== undefined) {
    const loc = normalizeLocation(input.location);
    if (!loc && !isUpdate) {
      throw new AppError('Valid location { lat, lng } is required', HTTP_STATUS.BAD_REQUEST, 'INVALID_LOCATION');
    }
    if (loc) data.location = loc;
  }
  if (input.fcmToken !== undefined) data.fcmToken = input.fcmToken || null;

  data.updatedAt = FieldValue.serverTimestamp();
  return sanitizeObject(data);
};

const toVendorResponse = (docSnap) => {
  const vendor = serializeDoc(docSnap);
  if (!vendor) return null;

  const operatingHours = vendor.operatingHours || DEFAULT_OPERATING_HOURS;
  const scheduleOpen = isVendorCurrentlyOpen(operatingHours);

  return {
    uid: vendor.uid || vendor.id,
    ownerName: vendor.ownerName || '',
    shopName: vendor.shopName || '',
    shopType: vendor.shopType || 'general',
    phone: vendor.phone || '',
    address: vendor.address || '',
    location: vendor.location || null,
    description: vendor.description || '',
    coverImage: vendor.coverImage || null,
    logo: vendor.logo || null,
    rating: Number(vendor.rating || 0),
    totalRatings: Number(vendor.totalRatings || 0),
    totalOrders: Number(vendor.totalOrders || 0),
    isActive: vendor.isActive !== false,
    isOpen: vendor.isOpen !== false,
    isCurrentlyOpen: vendor.isActive !== false && vendor.isOpen !== false && scheduleOpen,
    isVerified: Boolean(vendor.isVerified),
    vendorModel: vendor.vendorModel || VENDOR_MODELS.SELF_SERVICE,
    managementFee: Number(vendor.managementFee || 0),
    deliveryRadius: Number(vendor.deliveryRadius || DEFAULT_DELIVERY_RADIUS_KM),
    operatingHours,
    fcmToken: vendor.fcmToken || null,
    createdAt: vendor.createdAt || null,
    updatedAt: vendor.updatedAt || null,
  };
};

const findById = async (uid) => {
  if (!uid) return null;
  const snap = await vendorsCollection().doc(uid).get();
  return toVendorResponse(snap);
};

const findByPhone = async (phone) => {
  const normalized = normalizePhoneNumber(phone);
  if (!normalized) return null;
  const snap = await vendorsCollection().where('phone', '==', normalized).limit(1).get();
  if (snap.empty) return null;
  return toVendorResponse(snap.docs[0]);
};

const findAll = async ({
  shopType,
  vendorModel,
  isActive,
  search,
  onlyOpen,
} = {}) => {
  let query = vendorsCollection();
  if (isActive !== undefined) {
    query = query.where('isActive', '==', Boolean(isActive));
  }

  const snap = await query.get();
  let vendors = snap.docs.map(toVendorResponse);

  if (shopType) {
    vendors = vendors.filter((v) => v.shopType === shopType);
  }
  if (vendorModel) {
    vendors = vendors.filter((v) => v.vendorModel === vendorModel);
  }
  if (onlyOpen) {
    vendors = vendors.filter((v) => v.isCurrentlyOpen);
  }
  if (search) {
    const q = String(search).toLowerCase().trim();
    vendors = vendors.filter(
      (v) =>
        v.shopName.toLowerCase().includes(q) ||
        v.ownerName.toLowerCase().includes(q) ||
        v.shopType.toLowerCase().includes(q) ||
        v.address.toLowerCase().includes(q)
    );
  }

  return vendors.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const create = async (input) => {
  const data = buildVendorData(input, false);
  const docRef = vendorsCollection().doc(data.uid);
  const existing = await docRef.get();
  if (existing.exists) {
    throw new AppError('Vendor profile already exists for this uid', HTTP_STATUS.CONFLICT, 'VENDOR_EXISTS');
  }

  await docRef.set(data);
  const created = await docRef.get();
  return toVendorResponse(created);
};

const updateById = async (uid, updates) => {
  const docRef = vendorsCollection().doc(uid);
  const existing = await docRef.get();
  if (!existing.exists) {
    throw new AppError('Vendor not found', HTTP_STATUS.NOT_FOUND, 'VENDOR_NOT_FOUND');
  }

  const data = buildVendorData(updates, true);
  await docRef.update(data);
  const updated = await docRef.get();
  return toVendorResponse(updated);
};

module.exports = {
  COLLECTION: COLLECTIONS.VENDORS,
  DEFAULT_OPERATING_HOURS,
  buildVendorData,
  toVendorResponse,
  findById,
  findByPhone,
  findAll,
  create,
  updateById,
};
