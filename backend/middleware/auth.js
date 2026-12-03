const { auth, db } = require('../config/firebase');
const { COLLECTIONS, HTTP_STATUS, ROLES } = require('../utils/constants');
const { serializeDoc } = require('../utils/helpers');
const { AppError, asyncHandler } = require('./errorHandler');

const extractBearerToken = (req) => {
  const header = req.headers.authorization || req.headers.Authorization;
  if (!header || typeof header !== 'string') return null;
  const [scheme, token] = header.split(' ');
  if (!scheme || scheme.toLowerCase() !== 'bearer' || !token) return null;
  return token.trim();
};

const hydrateUserContext = async (decodedToken) => {
  const uid = decodedToken.uid;
  const userSnap = await db.collection(COLLECTIONS.USERS).doc(uid).get();
  const userProfile = serializeDoc(userSnap);

  let vendorProfile = null;
  const resolvedRole =
    userProfile?.role ||
    decodedToken.role ||
    (decodedToken.admin ? ROLES.ADMIN : null) ||
    ROLES.CUSTOMER;

  if (resolvedRole === ROLES.VENDOR || !userProfile) {
    const vendorSnap = await db.collection(COLLECTIONS.VENDORS).doc(uid).get();
    if (vendorSnap.exists) {
      vendorProfile = serializeDoc(vendorSnap);
    }
  }

  return {
    user: {
      uid,
      phone: userProfile?.phone || decodedToken.phone_number || null,
      email: userProfile?.email || decodedToken.email || null,
      name: userProfile?.name || decodedToken.name || vendorProfile?.ownerName || '',
      role: vendorProfile && !userProfile?.role ? ROLES.VENDOR : resolvedRole,
      isActive: userProfile?.isActive !== false,
      profileExists: Boolean(userProfile),
      profile: userProfile,
      claims: decodedToken,
    },
    vendor: vendorProfile,
  };
};

/**
 * Verifies Firebase ID token and attaches req.user (and req.vendor if vendor profile exists).
 */
const verifyToken = asyncHandler(async (req, _res, next) => {
  const token = extractBearerToken(req);
  if (!token) {
    throw new AppError(
      'Authorization header with Bearer token is required',
      HTTP_STATUS.UNAUTHORIZED,
      'MISSING_AUTH_TOKEN'
    );
  }

  const decoded = await auth.verifyIdToken(token, true);
  const { user, vendor } = await hydrateUserContext(decoded);

  if (!user.isActive) {
    throw new AppError(
      'Your account has been deactivated. Please contact support.',
      HTTP_STATUS.FORBIDDEN,
      'ACCOUNT_DEACTIVATED'
    );
  }

  req.user = user;
  req.vendor = vendor;
  next();
});

/**
 * Attaches req.user when a valid Bearer token is present, otherwise continues anonymously.
 */
const optionalAuth = asyncHandler(async (req, _res, next) => {
  const token = extractBearerToken(req);
  if (!token) {
    req.user = null;
    req.vendor = null;
    return next();
  }

  try {
    const decoded = await auth.verifyIdToken(token, true);
    const { user, vendor } = await hydrateUserContext(decoded);
    req.user = user;
    req.vendor = vendor;
  } catch (_err) {
    req.user = null;
    req.vendor = null;
  }
  return next();
});

const requireRole = (...allowedRoles) => (req, _res, next) => {
  if (!req.user) {
    return next(
      new AppError('Authentication required', HTTP_STATUS.UNAUTHORIZED, 'UNAUTHORIZED')
    );
  }

  const isAdminClaim = req.user.claims?.admin === true || req.user.role === ROLES.ADMIN;
  if (allowedRoles.includes(ROLES.ADMIN) && isAdminClaim) {
    return next();
  }

  if (!allowedRoles.includes(req.user.role)) {
    return next(
      new AppError(
        `Access denied. Required role: ${allowedRoles.join(' or ')}`,
        HTTP_STATUS.FORBIDDEN,
        'INSUFFICIENT_PERMISSIONS'
      )
    );
  }

  return next();
};

const requireAdmin = requireRole(ROLES.ADMIN);
const requireVendor = requireRole(ROLES.VENDOR, ROLES.ADMIN);
const requireCustomer = requireRole(ROLES.CUSTOMER, ROLES.ADMIN);

module.exports = {
  verifyToken,
  optionalAuth,
  requireRole,
  requireAdmin,
  requireVendor,
  requireCustomer,
};
