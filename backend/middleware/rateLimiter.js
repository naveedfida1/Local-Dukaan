const rateLimit = require('express-rate-limit');
const { env } = require('../config/env');
const { HTTP_STATUS } = require('../utils/constants');

const createRateLimiter = ({
  windowMs = env.RATE_LIMIT_WINDOW_MS,
  max = env.RATE_LIMIT_MAX,
  message = 'Too many requests, please try again later.',
  code = 'RATE_LIMIT_EXCEEDED',
} = {}) =>
  rateLimit({
    windowMs,
    max,
    standardHeaders: true,
    legacyHeaders: false,
    handler: (_req, res) => {
      res.status(HTTP_STATUS.TOO_MANY_REQUESTS).json({
        success: false,
        message,
        code,
      });
    },
  });

const generalLimiter = createRateLimiter({
  windowMs: env.RATE_LIMIT_WINDOW_MS,
  max: env.RATE_LIMIT_MAX,
  message: 'Too many API requests from this IP, please try again later.',
});

const authLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 30,
  message: 'Too many authentication attempts, please try again in 15 minutes.',
  code: 'AUTH_RATE_LIMIT',
});

const orderLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 40,
  message: 'Too many order requests, please slow down.',
  code: 'ORDER_RATE_LIMIT',
});

const paymentLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 20,
  message: 'Too many payment requests, please try again shortly.',
  code: 'PAYMENT_RATE_LIMIT',
});

const webhookLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  max: 300,
  message: 'Webhook rate limit exceeded.',
  code: 'WEBHOOK_RATE_LIMIT',
});

const strictLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 15,
  message: 'Too many sensitive requests, please wait before retrying.',
  code: 'STRICT_RATE_LIMIT',
});

module.exports = {
  createRateLimiter,
  generalLimiter,
  authLimiter,
  orderLimiter,
  paymentLimiter,
  webhookLimiter,
  strictLimiter,
};
