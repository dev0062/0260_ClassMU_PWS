const { Sequelize } = require('sequelize');
const pg = require('pg');

let cachedSequelize = null;

/**
 * Factory koneksi ORM Sequelize ke PostgreSQL (mendukung DATABASE_URL, POSTGRES_URL Supabase/Vercel,
 * maupun DB_NAME/DB_DATABASE, DB_USER, DB_PASSWORD/DB_PASS, DB_HOST, DB_PORT).
 */
function createSequelizeInstance(
  databaseUrl = process.env.DATABASE_URL || process.env.POSTGRES_URL || process.env.POSTGRES_PRISMA_URL
) {
  const poolConfig = {
    max: 5,
    min: 0,
    acquire: 30000,
    idle: 10000,
  };

  if (databaseUrl) {
    const isLocal =
      databaseUrl.includes('localhost') ||
      databaseUrl.includes('127.0.0.1') ||
      process.env.DATABASE_SSL === 'false';
    const useSsl = process.env.DATABASE_SSL === 'true' || !isLocal;

    return new Sequelize(databaseUrl, {
      dialect: 'postgres',
      dialectModule: pg,
      logging: false,
      ...(useSsl
        ? { dialectOptions: { ssl: { require: true, rejectUnauthorized: false } } }
        : {}),
      pool: poolConfig,
    });
  }

  const dbName = process.env.DB_NAME || process.env.DB_DATABASE;
  const dbUser = process.env.DB_USER;
  const dbPassword = process.env.DB_PASSWORD || process.env.DB_PASS || '';
  const dbHost = process.env.DB_HOST;
  const dbPort = process.env.DB_PORT;

  if (dbName && dbUser && dbHost) {
    const isLocal =
      dbHost === 'localhost' ||
      dbHost === '127.0.0.1' ||
      process.env.DATABASE_SSL === 'false';
    const useSsl = process.env.DATABASE_SSL === 'true' || !isLocal;

    return new Sequelize(dbName, dbUser, dbPassword, {
      host: dbHost,
      port: Number(dbPort) || 5432,
      dialect: 'postgres',
      dialectModule: pg,
      logging: false,
      ...(useSsl
        ? { dialectOptions: { ssl: { require: true, rejectUnauthorized: false } } }
        : {}),
      pool: poolConfig,
    });
  }

  throw new Error(
    'Konfigurasi database belum diisi di .env (gunakan DATABASE_URL / POSTGRES_URL atau DB_NAME, DB_USER, DB_PASSWORD, DB_HOST, DB_PORT).'
  );
}

function getSequelizeInstance() {
  if (!cachedSequelize) {
    cachedSequelize = createSequelizeInstance();
  }
  return cachedSequelize;
}

module.exports = {
  createSequelizeInstance,
  getSequelizeInstance,
};
