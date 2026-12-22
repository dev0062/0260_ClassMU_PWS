const express = require('express');
const { createApp } = require('../src/app');
const { ensureSrsExtensions } = require('../src/config/ensureSchema');
const swaggerRouter = require('../docs/swagger');

let cachedApp = null;
let schemaPromise = null;

function createFallbackApp(initError) {
  const fallback = express();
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
