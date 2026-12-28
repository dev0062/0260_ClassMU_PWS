/**
 * Entrypoint Serverless Function Vercel untuk Express.js.
 * Menggunakan handler terpadu dari src/app.js agar kompatibel baik dengan vercel.json maupun preset Express Vercel.
 */
module.exports = require('../src/app');
