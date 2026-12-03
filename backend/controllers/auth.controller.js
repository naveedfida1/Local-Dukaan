const { auth } = require('../config/firebase');
const { HTTP_STATUS, ROLES, VENDOR_MODELS } = require('../utils/constants');
const { buildSuccessResponse, normalizePhoneNumber } = require('../utils/helpers');
const { AppError, asyncHandler } = require('../middleware/errorHandler');
const UserModel = require('../models/User');
const VendorModel = require('../models/Vendor');

const setRoleClaimSafely = async (uid, role) => {
  try {
    await auth.setCustomUserClaims(uid, { role, admin: role === ROLES.ADMIN });
  } catch (_err) {
    // Non-fatal in local environments without IAM token signing privileges
  }
};

/**
 * POST /api/auth/register
 * Registers or completes user profile in Firestore after Firebase Auth OTP sign-in.
 */
const register = asyncHandler(async (req, res) => {
  const uid = req.user.uid;
  const requestedRole = req.body.role === ROLES.VENDOR ? ROLES.VENDOR : ROLES.CUSTOMER;
  const phone = req.body.phone
    ? normalizePhoneNumber(req.body.phone)
    : req.user.phone || '';

  const user = await UserModel.createOrUpsert({
    uid,
    name: req.body.name,
    phone,
    email: req.body.email || req.user.email || null,
    address: req.body.address || '',
    location: req.body.location || null,
    role: req.user.role === ROLES.ADMIN ? ROLES.ADMIN : requestedRole,
    fcmToken: req.body.fcmToken || null,
    lastLoginAt: new Date().toISOString(),
  });

  await setRoleClaimSafely(uid, user.role);

  let vendor = await VendorModel.findById(uid);
  if (
    requestedRole === ROLES.VENDOR &&
    !vendor &&
    req.body.shopName &&
    req.body.shopType &&
    req.body.location
  ) {
    vendor = await VendorModel.create({
      uid,
      ownerName: req.body.ownerName || req.body.name,
      shopName: req.body.shopName,
      shopType: req.body.shopType,
      phone,
      address: req.body.address || '',
      location: req.body.location,
      description: req.body.description || '',
      vendorModel: VENDOR_MODELS.SELF_SERVICE,
      fcmToken: req.body.fcmToken || null,
    });
  }

  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.CREATED,
    message: 'User registered successfully',
    data: { user, vendor },
  });
});

/**
 * POST /api/auth/login
 * Verifies Firebase ID token (via verifyToken middleware) and returns user/vendor profile.
 */
const login = asyncHandler(async (req, res) => {
  const uid = req.user.uid;
  const fcmToken = req.body.fcmToken;

  let user = await UserModel.findById(uid);
  if (!user) {
    user = await UserModel.createOrUpsert({
      uid,
      name: req.user.name || req.user.claims?.name || 'LocalDukan User',
      phone: req.user.phone || '',
      email: req.user.email || null,
      role: req.user.role || ROLES.CUSTOMER,
      fcmToken: fcmToken || null,
      lastLoginAt: new Date().toISOString(),
    });
  } else {
    user = await UserModel.updateById(uid, {
      lastLoginAt: new Date().toISOString(),
      ...(fcmToken !== undefined ? { fcmToken } : {}),
    });
  }

  let vendor = await VendorModel.findById(uid);
  if (vendor && fcmToken !== undefined) {
    vendor = await VendorModel.updateById(uid, { fcmToken });
  }

  return buildSuccessResponse(res, {
    statusCode: HTTP_STATUS.OK,
    message: 'Authentication verified',
    data: { user, vendor },
  });
});

/**
 * GET /api/auth/me
 */
const getMe = asyncHandler(async (req, res) => {
  const user = await UserModel.findById(req.user.uid);
  const vendor = await VendorModel.findById(req.user.uid);

  if (!user && !vendor) {
    throw new AppError('User profile not found. Please complete registration.', HTTP_STATUS.NOT_FOUND, 'PROFILE_NOT_FOUND');
  }

  return buildSuccessResponse(res, {
    message: 'Profile retrieved successfully',
    data: { user, vendor },
  });
});

/**
 * PUT /api/auth/profile
 */
const updateProfile = asyncHandler(async (req, res) => {
  const uid = req.user.uid;
  const allowedFields = {};

  ['name', 'phone', 'email', 'address', 'location'].forEach((field) => {
    if (req.body[field] !== undefined) {
      allowedFields[field] = req.body[field];
    }
  });

  if (Object.keys(allowedFields).length === 0) {
    throw new AppError('No updatable fields provided', HTTP_STATUS.BAD_REQUEST, 'EMPTY_UPDATE');
  }

  const user = await UserModel.updateById(uid, allowedFields);
  return buildSuccessResponse(res, {
    message: 'Profile updated successfully',
    data: { user },
  });
});

/**
 * PUT /api/auth/fcm-token
 */
const updateFcmToken = asyncHandler(async (req, res) => {
  const uid = req.user.uid;
  const { fcmToken } = req.body;

  const existingUser = await UserModel.findById(uid);
  const user = existingUser ? await UserModel.updateById(uid, { fcmToken }) : null;

  const existingVendor = await VendorModel.findById(uid);
  const vendor = existingVendor ? await VendorModel.updateById(uid, { fcmToken }) : null;

  return buildSuccessResponse(res, {
    message: 'FCM token updated successfully',
    data: { fcmToken, userUpdated: Boolean(user), vendorUpdated: Boolean(vendor) },
  });
});

/**
 * POST /api/auth/logout
 */
const logout = asyncHandler(async (req, res) => {
  const uid = req.user.uid;
  await UserModel.clearFcmToken(uid);

  const vendor = await VendorModel.findById(uid);
  if (vendor) {
    await VendorModel.updateById(uid, { fcmToken: null });
  }

  try {
    await auth.revokeRefreshTokens(uid);
  } catch (_err) {
    // Non-fatal if emulator or limited permissions
  }

  return buildSuccessResponse(res, {
    message: 'Logged out successfully',
    data: { uid },
  });
});

module.exports = {
  register,
  login,
  getMe,
  updateProfile,
  updateFcmToken,
  logout,
};
