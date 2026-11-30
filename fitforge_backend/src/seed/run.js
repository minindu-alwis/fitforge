'use strict';
const { env, assertProductionConfig } = require('../config/env');
const { connectDatabase, disconnectDatabase } = require('../db/connect');
const { ensureBuiltInExercises } = require('./ensureLibrary');

(async () => {
  assertProductionConfig();
  await connectDatabase(env.mongoUri);
  const inserted = await ensureBuiltInExercises();
  console.log(`Built-in exercises inserted: ${inserted}`);
  await disconnectDatabase();
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
