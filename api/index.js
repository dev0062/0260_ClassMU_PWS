const { createApp, createFallbackApp } = require('../src/app');
const { ensureSrsExtensions } = require('../src/config/ensureSchema');

let cachedApp = null;
let schemaPromise = null;

/**
 * Entrypoint Serverless Function Vercel untuk Express.js.
 * Menjamin /api-docs dan /openapi.json tetap dapat diakses dan menyelaraskan skema sekali saat cold start.
 */
module.exports = async (req, res) => {
  if (!cachedApp) {
    try {
      cachedApp = createApp();
    } catch (err) {
      const fallback = createFallbackApp(err);
      return fallback(req, res);
    }
  }

  if (cachedApp.locals?.sequelize && !schemaPromise && req.url?.startsWith('/api')) {
    schemaPromise = ensureSrsExtensions(cachedApp.locals.sequelize).catch((err) => {
      console.error('Gagal menyelaraskan skema SRS pada cold start:', err.message);
      schemaPromise = null;
    });
  }
  if (schemaPromise && req.url?.startsWith('/api')) {
    await schemaPromise;
  }

  return cachedApp(req, res);
};
