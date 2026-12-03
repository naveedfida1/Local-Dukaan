const { db, FieldValue } = require('../config/firebase');
const { COLLECTIONS, HTTP_STATUS, ROLES } = require('../utils/constants');
const {
  normalizeLocation,
  normalizePhoneNumber,
  sanitizeObject,
  serializeDoc,
} = require('../utils/helpers');
const { AppError } = require('../middleware/errorHandler');

const usersCollection = () => db.collection(COLLECTIONS.USERS);

const buildUserData = (input = {}, isUpdate = false) => {
  const data = {};

  if (!isUpdate) {
    if (!input.uid) {
      throw new AppError('User uid is required', HTTP_STATUS.BAD_REQUEST, 'MISSING_UID');
    }
    data.uid = String(input.uid).trim();
    data.role = Object.values(ROLES).includes(input.role) ? input.role : ROLES.CUSTOMER;
    data.isActive = input.isActive !== undefined ? Boolean(input.isActive) : true;
    data.createdAt = FieldValue.serverTimestamp();
  } else if (input.role !== undefined && Object.values(ROLES).includes(input.role)) {
    data.role = input.role;
  }

  if (input.name !== undefined) data.name = String(input.name).trim();
  if (input.phone !== undefined) data.phone = normalizePhoneNumber(String(input.phone));
  if (input.email !== undefined) data.email = input.email ? String(input.email).trim().toLowerCase() : null;
  if (input.address !== undefined) data.address = input.address ? String(input.address).trim() : '';
  if (input.location !== undefined) data.location = normalizeLocation(input.location);
  if (input.fcmToken !== undefined) data.fcmToken = input.fcmToken ? String(input.fcmToken).trim() : null;
  if (input.isActive !== undefined && isUpdate) data.isActive = Boolean(input.isActive);
  if (input.lastLoginAt !== undefined) data.lastLoginAt = input.lastLoginAt;

  data.updatedAt = FieldValue.serverTimestamp();

  return sanitizeObject(data);
};

const toUserResponse = (docSnap) => {
  const user = serializeDoc(docSnap);
  if (!user) return null;
  return {
    uid: user.uid || user.id,
    name: user.name || '',
    phone: user.phone || '',
    email: user.email || null,
    address: user.address || '',
    location: user.location || null,
    role: user.role || ROLES.CUSTOMER,
    isActive: user.isActive !== false,
    fcmToken: user.fcmToken || null,
    lastLoginAt: user.lastLoginAt || null,
    createdAt: user.createdAt || null,
    updatedAt: user.updatedAt || null,
  };
};

const findById = async (uid) => {
  if (!uid) return null;
  const snap = await usersCollection().doc(uid).get();
  return toUserResponse(snap);
};

const findByPhone = async (phone) => {
  const normalized = normalizePhoneNumber(phone);
  if (!normalized) return null;
  const snap = await usersCollection().where('phone', '==', normalized).limit(1).get();
  if (snap.empty) return null;
  return toUserResponse(snap.docs[0]);
};

const findByRole = async (role) => {
  const snap = await usersCollection().where('role', '==', role).get();
  return snap.docs.map(toUserResponse);
};

const findAll = async ({ role, search } = {}) => {
  let query = usersCollection();
  if (role) {
    query = query.where('role', '==', role);
  }
  const snap = await query.get();
  let users = snap.docs.map(toUserResponse);

  if (search) {
    const q = String(search).toLowerCase().trim();
    users = users.filter(
      (u) =>
        (u.name && u.name.toLowerCase().includes(q)) ||
        (u.phone && u.phone.toLowerCase().includes(q)) ||
        (u.email && u.email.toLowerCase().includes(q))
    );
  }

  return users.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
};

const createOrUpsert = async (input) => {
  const data = buildUserData(input, false);
  const docRef = usersCollection().doc(data.uid);
  const existing = await docRef.get();

  if (existing.exists) {
    const updateData = buildUserData(input, true);
    await docRef.set(updateData, { merge: true });
  } else {
    await docRef.set(data);
  }

  const updated = await docRef.get();
  return toUserResponse(updated);
};

const updateById = async (uid, updates) => {
  const docRef = usersCollection().doc(uid);
  const existing = await docRef.get();
  if (!existing.exists) {
    throw new AppError('User not found', HTTP_STATUS.NOT_FOUND, 'USER_NOT_FOUND');
  }

  const data = buildUserData(updates, true);
  await docRef.update(data);
  const updated = await docRef.get();
  return toUserResponse(updated);
};

const clearFcmToken = async (uid) => {
  const docRef = usersCollection().doc(uid);
  const snap = await docRef.get();
  if (!snap.exists) return null;
  await docRef.update({
    fcmToken: null,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return true;
};

module.exports = {
  COLLECTION: COLLECTIONS.USERS,
  buildUserData,
  toUserResponse,
  findById,
  findByPhone,
  findByRole,
  findAll,
  createOrUpsert,
  updateById,
  clearFcmToken,
};
