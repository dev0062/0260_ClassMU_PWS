require('dotenv').config();
const express = require('express');
const cors = require('cors');
const morgan = require('morgan');

const { initModels } = require('./models');
const PasswordHasher = require('./utils/PasswordHasher');
const JwtTokenService = require('./utils/JwtTokenService');
const ConsoleNotificationService = require('./utils/ConsoleNotificationService');
const RealtimeHub = require('./utils/realtimeHub');
const ReactionStore = require('./utils/reactionStore');
const { createAuthenticateToken } = require('./middleware/authMiddleware');
const notFoundHandler = require('./middleware/notFoundHandler');
const errorHandler = require('./middleware/errorHandler');

const HealthController = require('./controllers/HealthController');
const AuthController = require('./controllers/AuthController');
const UserController = require('./controllers/UserController');
const CourseController = require('./controllers/CourseController');
const KrsController = require('./controllers/KrsController');
const BroadcastController = require('./controllers/BroadcastController');
const UploadController = require('./controllers/UploadController');
const createApiRouter = require('./routes');
const swaggerRouter = require('../docs/swagger');

/**
 * Bootstrap Express.js (Vercel Serverless & Lokal):
 * Swagger UI (/api-docs, /openapi.json) + Routes -> Middleware -> Controller -> Model / ORM (Sequelize PostgreSQL).
 */
function createApp({ sequelize } = {}) {
  const app = express();
  const models = initModels(sequelize);

  const passwordHasher = new PasswordHasher();
  const tokenService = new JwtTokenService();
  const notificationService = new ConsoleNotificationService({ models });
  const realtimeHub = new RealtimeHub();
  const reactionStore = new ReactionStore();
  const authenticateToken = createAuthenticateToken(tokenService, { models });

  const controllers = {
    authenticateToken,
    realtimeHub,
    healthController: new HealthController({ sequelize: models.sequelize }),
    authController: new AuthController({ models, passwordHasher, tokenService, realtimeHub }),
    userController: new UserController({ models, passwordHasher, realtimeHub }),
    courseController: new CourseController({ models, realtimeHub }),
    krsController: new KrsController({ models, realtimeHub }),
    broadcastController: new BroadcastController({ models, notificationService, realtimeHub, reactionStore }),
    uploadController: new UploadController(),
  };

  app.use(cors());
  app.use(express.json());
  app.use(morgan('dev'));

  // Dokumentasi Swagger UI & OpenAPI dapat diakses tanpa login dan tanpa koneksi database.
  app.use(swaggerRouter);

  app.get('/', (_req, res) => {
    res.json({
      service: 'ClassMU API — 0260_ClassMU_PWS (Express.js — Vercel)',
      status: 'ok',
      docs: '/api-docs',
      openapi: '/openapi.json',
    });
  });

  app.use('/api', createApiRouter(controllers));
  app.use(notFoundHandler);
  app.use(errorHandler);

  app.locals.sequelize = models.sequelize;
  return app;
}

/**
 * Aplikasi fallback saat konfigurasi database belum diisi agar /api-docs dan /openapi.json tetap dapat diakses.
 */
function createFallbackApp(initError) {
  const fallback = express();
  fallback.use(cors());
  fallback.use(swaggerRouter);
  fallback.get('/', (_req, res) => {
    res.json({
      service: 'ClassMU API — 0260_ClassMU_PWS (Express.js — Vercel)',
      status: 'degraded',
      docs: '/api-docs',
      openapi: '/openapi.json',
      message: initError.message,
    });
  });
  fallback.use('/api', (_req, res) => {
    res.status(500).json({ message: initError.message });
  });
  return fallback;
}

let defaultApp = null;
let defaultSchemaPromise = null;

/**
 * Default handler untuk Vercel Express preset (`module.exports` harus berupa function/Express app).
 * Tetap menyediakan properti `createApp` dan `createFallbackApp` untuk server lokal & pengujian.
 */
async function defaultAppHandler(req, res) {
  if (!defaultApp) {
    try {
      defaultApp = createApp();
    } catch (err) {
      defaultApp = createFallbackApp(err);
    }
  }

  if (defaultApp.locals?.sequelize && !defaultSchemaPromise && req.url?.startsWith('/api')) {
    const { ensureSrsExtensions } = require('./config/ensureSchema');
    defaultSchemaPromise = ensureSrsExtensions(defaultApp.locals.sequelize).catch((err) => {
      console.error('Gagal menyelaraskan skema SRS:', err.message);
      defaultSchemaPromise = null;
    });
  }
  if (defaultSchemaPromise && req.url?.startsWith('/api')) {
    await defaultSchemaPromise;
  }

  return defaultApp(req, res);
}

defaultAppHandler.createApp = createApp;
defaultAppHandler.createFallbackApp = createFallbackApp;

module.exports = defaultAppHandler;
