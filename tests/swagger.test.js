// Smoke test dokumentasi Swagger/OpenAPI, parity router Express 4, Vercel fallback, dan JWT tanpa database sungguhan.
const assert = require('node:assert/strict');
const test = require('node:test');
const { Sequelize } = require('sequelize');

const { createApp } = require('../src/app');
const createApiRouter = require('../src/routes');
const { createSequelizeInstance } = require('../src/config/database');

function extractRouterPaths(router, prefix = '') {
  const routes = [];
  const stack = router?.stack || [];
  for (const layer of stack) {
    if (layer.route) {
      const routePath = `${prefix}${layer.route.path === '/' ? '' : layer.route.path}`.replace(
        /:(\w+)/g,
        '{$1}'
      );
      for (const method of Object.keys(layer.route.methods)) {
        if (layer.route.methods[method]) {
          routes.push(`${method} ${routePath || '/'}`);
        }
      }
    } else if (layer.name === 'router' && layer.handle?.stack) {
      const raw = layer.regexp?.source || '';
      const match = raw.match(/^\^\\\/([^\\/?]+(?:\\\/[^\\/?]+)*)/);
      const subPrefix = match ? `/${match[1].replace(/\\\//g, '/')}` : '';
      routes.push(...extractRouterPaths(layer.handle, `${prefix}${subPrefix}`));
    }
  }
  return routes;
}

const PUBLIC_OPERATIONS = new Set([
  'get /health',
  'post /auth/register',
  'post /auth/login',
  'post /auth/refresh',
  'get /uploads/{filename}',
]);

test('Swagger, OpenAPI 3.0.3, JWT Bearer, dan parity seluruh operasi router ClassMU', async () => {
  const prevSecret = process.env.JWT_SECRET;
  process.env.JWT_SECRET = 'test-only-swagger-secret-key';

  const sequelize = new Sequelize('postgres://user:pass@localhost:5432/test_db', {
    dialect: 'postgres',
    logging: false,
  });
  const app = createApp({ sequelize });
  const server = app.listen(0, '127.0.0.1');

  try {
    await new Promise((resolve, reject) => {
      server.once('listening', resolve);
      server.once('error', reject);
    });

    const base = `http://127.0.0.1:${server.address().port}`;

    const docs = await fetch(`${base}/api-docs`);
    assert.equal(docs.status, 200);
    assert.match(await docs.text(), /SwaggerUIBundle/);

    const specRes = await fetch(`${base}/openapi.json`);
    assert.equal(specRes.status, 200);
    const spec = await specRes.json();
    assert.equal(spec.openapi, '3.0.3');
    assert.equal(spec.servers[0].url, '/api');
    assert.ok(spec.components.securitySchemes.bearerAuth);

    const noop = () => {};
    const noopController = new Proxy({}, { get: () => noop });
    const apiRouter = createApiRouter({
      authenticateToken: noop,
      realtimeHub: { subscribe: noop },
      healthController: noopController,
      authController: noopController,
      userController: noopController,
      courseController: noopController,
      krsController: noopController,
      broadcastController: noopController,
      uploadController: noopController,
    });

    const actual = extractRouterPaths(apiRouter);
    const documented = Object.entries(spec.paths).flatMap(([p, ops]) =>
      Object.keys(ops).map((m) => `${m} ${p}`)
    );
    assert.deepEqual(documented.sort(), actual.sort());
    assert.equal(documented.length, 35);

    for (const [pathKey, ops] of Object.entries(spec.paths)) {
      for (const [method, op] of Object.entries(ops)) {
        const key = `${method} ${pathKey}`;
        assert.deepEqual(
          op.security,
          PUBLIC_OPERATIONS.has(key) ? [] : [{ bearerAuth: [] }],
          `Security mismatch on ${key}`
        );
      }
    }

    const verifyRefs = (node) => {
      if (!node || typeof node !== 'object') return;
      if (node.$ref) {
        const schemaName = node.$ref.split('/').pop();
        assert.ok(spec.components.schemas[schemaName], `Missing schema: ${node.$ref}`);
      }
      for (const child of Object.values(node)) {
        verifyRefs(child);
      }
    };
    verifyRefs(spec);

    const protectedRes = await fetch(`${base}/api/courses`);
    assert.equal(protectedRes.status, 401);
    assert.equal((await protectedRes.json()).message, 'Token autentikasi tidak ditemukan.');

    const emptyLoginRes = await fetch(`${base}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: '{}',
    });
    assert.equal(emptyLoginRes.status, 400);
  } finally {
    if (prevSecret === undefined) delete process.env.JWT_SECRET;
    else process.env.JWT_SECRET = prevSecret;
    await new Promise((resolve) => server.close(resolve));
  }
});

test('Database Config: mendukung POSTGRES_URL untuk integrasi Supabase Vercel dan export handler Vercel', () => {
  const appModule = require('../src/app');
  assert.equal(typeof appModule, 'function');
  assert.equal(typeof appModule.createApp, 'function');

  const seq = createSequelizeInstance(
    'postgresql://postgres:pass@aws-1-ap-southeast-1.pooler.supabase.com:6543/postgres?sslmode=require&supa=base-pooler.x'
  );
  assert.equal(seq.getDialect(), 'postgres');
  assert.equal(seq.connectionManager.config.dialectOptions.ssl.rejectUnauthorized, false);
});
