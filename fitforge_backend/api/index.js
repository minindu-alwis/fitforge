'use strict';
/**
 * Vercel entry point. Vercel runs the API as a serverless function instead of a long-running
 * process, so there is no app.listen() here: every request is handed to the same Express app
 * that src/server.js uses locally.
 *
 * The MongoDB connection and the built-in exercise check run once per function instance and are
 * reused by later requests while the instance stays warm. If the database cannot be reached the
 * promise is dropped, so the next request tries again instead of failing forever.
 */
const { env, assertProductionConfig } = require('../src/config/env');
const { connectDatabase } = require('../src/db/connect');
const { ensureBuiltInExercises } = require('../src/seed/ensureLibrary');
const { createApp } = require('../src/app');

const app = createApp();
let ready;

function ensureReady() {
  if (!ready) {
    ready = (async () => {
      assertProductionConfig();
      await connectDatabase(env.mongoUri);
      await ensureBuiltInExercises();
    })().catch((err) => {
      ready = undefined;
      throw err;
    });
  }
  return ready;
}

module.exports = async function handler(req, res) {
  try {
    await ensureReady();
  } catch (err) {
    console.error('Startup failed:', err.message);
    res.statusCode = 503;
    res.setHeader('Content-Type', 'application/json');
    res.end(JSON.stringify({ error: { code: 'SERVER_STARTING', message: 'The server could not reach its database. Please try again.' } }));
    return;
  }
  app(req, res);
};

module.exports.ensureReady = ensureReady;
