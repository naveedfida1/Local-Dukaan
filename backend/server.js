const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const compression = require('compression');

const { env, getIntegrationStatus, validateEnv } = require('./config/env');
const { isFirebaseConfigured } = require('./config/firebase');
const { generalLimiter } = require('./middleware/rateLimiter');
const { errorHandler, notFoundHandler } = require('./middleware/errorHandler');

const authRoutes = require('./routes/auth.routes');
const customerRoutes = require('./routes/customer.routes');
const vendorRoutes = require('./routes/vendor.routes');
const productRoutes = require('./routes/product.routes');
const orderRoutes = require('./routes/order.routes');
const paymentRoutes = require('./routes/payment.routes');
const adminRoutes = require('./routes/admin.routes');
const reviewRoutes = require('./routes/review.routes');

validateEnv({
  strict: env.NODE_ENV === 'production',
  silent: env.NODE_ENV === 'test',
});

const app = express();

app.set('trust proxy', 1);

// Security & Performance Middleware
app.use(helmet());

const allowedOrigins = env.CORS_ORIGIN
  ? env.CORS_ORIGIN.split(',').map((origin) => origin.trim()).filter(Boolean)
  : ['*'];

app.use(
  cors({
    origin: (origin, callback) => {
      if (!origin || allowedOrigins.includes('*') || allowedOrigins.includes(origin)) {
        return callback(null, true);
      }
      return callback(new Error(`CORS blocked origin: ${origin}`));
    },
    credentials: true,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization'],
  })
);

app.use(compression());
app.use(express.json({ limit: '2mb' }));
app.use(express.urlencoded({ extended: true, limit: '2mb' }));

if (env.NODE_ENV !== 'test') {
  app.use(morgan(env.NODE_ENV === 'production' ? 'combined' : 'dev'));
}

app.use('/api', generalLimiter);

// Root & Health Check Routes
app.get('/', (_req, res) => {
  res.json({
    success: true,
    service: 'LocalDukan REST API',
    version: '1.0.0',
    database: 'Firebase Firestore',
    health: '/health',
  });
});

app.get('/health', (_req, res) => {
  res.json({
    success: true,
    status: 'ok',
    environment: env.NODE_ENV,
    uptimeSeconds: Math.round(process.uptime()),
    firebaseConfigured: isFirebaseConfigured,
    integrations: getIntegrationStatus(),
    timestamp: new Date().toISOString(),
  });
});

// Mount API Routes
app.use('/api/auth', authRoutes);
app.use('/api/customers', customerRoutes);
app.use('/api/vendors', vendorRoutes);
app.use('/api/products', productRoutes);
app.use('/api/orders', orderRoutes);
app.use('/api/payments', paymentRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/reviews', reviewRoutes);

// 404 & Global Error Handler
app.use(notFoundHandler);
app.use(errorHandler);

let server = null;

const startServer = (port = env.PORT) => {
  server = app.listen(port, () => {
    console.log(
      `[LocalDukan API] Running on port ${port} (${env.NODE_ENV}) | Firebase: ${
        isFirebaseConfigured ? 'configured' : 'sandbox/emulator'
      }`
    );
  });
  return server;
};

const shutdown = (signal) => {
  console.log(`[LocalDukan API] Received ${signal}. Shutting down gracefully...`);
  if (server) {
    server.close(() => {
      console.log('[LocalDukan API] HTTP server closed.');
      process.exit(0);
    });
  } else {
    process.exit(0);
  }
};

process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));

if (require.main === module) {
  startServer();
}

module.exports = { app, startServer };
