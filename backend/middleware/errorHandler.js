const { HTTP_STATUS } = require('../utils/constants');
const { env } = require('../config/env');

class AppError extends Error {
  constructor(message, statusCode = HTTP_STATUS.INTERNAL_SERVER_ERROR, code = 'APP_ERROR', details = null) {
    super(message);
    this.name = 'AppError';
    this.statusCode = statusCode;
    this.code = code;
    this.details = details;
    this.isOperational = true;
    Error.captureStackTrace(this, this.constructor);
  }
}

const asyncHandler = (fn) => (req, res, next) => {
  Promise.resolve(fn(req, res, next)).catch(next);
};

const notFoundHandler = (req, _res, next) => {
  next(
    new AppError(
      `Route not found: ${req.method} ${req.originalUrl}`,
      HTTP_STATUS.NOT_FOUND,
      'ROUTE_NOT_FOUND'
    )
  );
};

const mapKnownError = (err) => {
  if (err instanceof AppError) {
    return err;
  }

  // Express JSON body parse errors
  if (err.type === 'entity.parse.failed' || (err instanceof SyntaxError && err.status === 400)) {
    return new AppError('Invalid JSON payload in request body', HTTP_STATUS.BAD_REQUEST, 'INVALID_JSON');
  }

  // CORS origin blocked
  if (err.message && err.message.startsWith('CORS blocked')) {
    return new AppError(err.message, HTTP_STATUS.FORBIDDEN, 'CORS_FORBIDDEN');
  }

  // Firebase Auth errors
  const code = err.code || '';
  if (typeof code === 'string' && code.startsWith('auth/')) {
    const authErrorMap = {
      'auth/id-token-expired': [HTTP_STATUS.UNAUTHORIZED, 'TOKEN_EXPIRED', 'Authentication token has expired'],
      'auth/id-token-revoked': [HTTP_STATUS.UNAUTHORIZED, 'TOKEN_REVOKED', 'Authentication token has been revoked'],
      'auth/argument-invalid': [HTTP_STATUS.UNAUTHORIZED, 'INVALID_TOKEN', 'Invalid authentication token'],
      'auth/invalid-id-token': [HTTP_STATUS.UNAUTHORIZED, 'INVALID_TOKEN', 'Invalid authentication token'],
      'auth/user-not-found': [HTTP_STATUS.NOT_FOUND, 'AUTH_USER_NOT_FOUND', 'User account not found'],
      'auth/phone-number-already-exists': [
        HTTP_STATUS.CONFLICT,
        'PHONE_EXISTS',
        'Phone number is already registered',
      ],
      'auth/email-already-exists': [HTTP_STATUS.CONFLICT, 'EMAIL_EXISTS', 'Email is already registered'],
    };

    const mapped = authErrorMap[code];
    if (mapped) {
      return new AppError(mapped[2], mapped[0], mapped[1]);
    }
    return new AppError(err.message || 'Firebase authentication error', HTTP_STATUS.UNAUTHORIZED, 'AUTH_ERROR');
  }

  // Firestore gRPC numeric error codes
  if (err.code === 5 || err.code === 'not-found') {
    return new AppError('Requested Firestore document was not found', HTTP_STATUS.NOT_FOUND, 'FIRESTORE_NOT_FOUND');
  }
  if (err.code === 6 || err.code === 'already-exists') {
    return new AppError('Document already exists', HTTP_STATUS.CONFLICT, 'FIRESTORE_ALREADY_EXISTS');
  }
  if (err.code === 7 || err.code === 'permission-denied') {
    return new AppError('Database permission denied', HTTP_STATUS.FORBIDDEN, 'FIRESTORE_PERMISSION_DENIED');
  }

  // Axios external API error
  if (err.isAxiosError) {
    const upstreamStatus = err.response?.status || HTTP_STATUS.BAD_GATEWAY;
    const statusCode = upstreamStatus >= 500 ? HTTP_STATUS.BAD_GATEWAY : HTTP_STATUS.BAD_REQUEST;
    return new AppError(
      err.response?.data?.error?.message || err.message || 'External service request failed',
      statusCode,
      'EXTERNAL_SERVICE_ERROR'
    );
  }

  return new AppError(
    err.message || 'Internal Server Error',
    err.statusCode || HTTP_STATUS.INTERNAL_SERVER_ERROR,
    err.code || 'INTERNAL_SERVER_ERROR',
    err.details || null
  );
};

const errorHandler = (err, req, res, _next) => {
  const normalized = mapKnownError(err);

  if (normalized.statusCode >= 500 || env.NODE_ENV === 'development') {
    console.error(`[ERROR] ${req.method} ${req.originalUrl} -> ${normalized.statusCode} ${normalized.code}:`, err.message);
  }

  const response = {
    success: false,
    message: normalized.message,
    code: normalized.code,
  };

  if (normalized.details) {
    response.details = normalized.details;
  }

  if (env.NODE_ENV === 'development' && err.stack) {
    response.stack = err.stack;
  }

  return res.status(normalized.statusCode).json(response);
};

module.exports = {
  AppError,
  asyncHandler,
  notFoundHandler,
  errorHandler,
};
