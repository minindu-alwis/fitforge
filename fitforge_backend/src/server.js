'use strict';
const { env, aiMode, assertProductionConfig } = require('./config/env');
const { connectDatabase, disconnectDatabase } = require('./db/connect');
const { ensureBuiltInExercises } = require('./seed/ensureLibrary');
const { createApp } = require('./app');

async function start() {
  assertProductionConfig();
  await connectDatabase(env.mongoUri);
  const inserted = await ensureBuiltInExercises();
  console.log(`MongoDB connected. Built-in exercises added: ${inserted}. AI mode: ${aiMode()}.`);

  const server = createApp().listen(env.port, () => console.log(`FitForge API listening on port ${env.port}`));

  const shutdown = async (signal) => {
    console.log(`${signal} received, shutting down`);
    server.close(async () => {
      await disconnectDatabase();
      process.exit(0);
    });
  };
  process.on('SIGTERM', shutdown);
  process.on('SIGINT', shutdown);
}

start().catch((err) => {
  console.error('Failed to start server:', err.message);
  process.exit(1);
});
