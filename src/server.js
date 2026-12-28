const { createApp, createFallbackApp } = require('./app');
const { ensureSrsExtensions } = require('./config/ensureSchema');

async function startServer() {
  const PORT = process.env.PORT || 8080;
  let app;

  try {
    app = createApp();
    await app.locals.sequelize.authenticate();
    await ensureSrsExtensions(app.locals.sequelize);
    console.log('Koneksi PostgreSQL melalui Sequelize ORM berhasil.');
  } catch (err) {
    if (!app) {
      app = createFallbackApp(err);
    }
    console.error('Peringatan koneksi database:', err.message);
  }

  return app.listen(PORT, () => {
    console.log(`ClassMU REST API berjalan di http://localhost:${PORT}`);
    console.log(`Swagger UI: http://localhost:${PORT}/api-docs`);
  });
}

if (require.main === module) {
  startServer();
}

module.exports = { createApp, startServer };
