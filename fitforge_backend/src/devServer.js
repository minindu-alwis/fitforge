'use strict';
/**
 * Local development server with a throw-away in-memory MongoDB (mongodb-memory-server).
 * Lets the whole stack run on a laptop without an Atlas account:
 *   npm run dev:memory   ->   http://localhost:3000  (Android emulator: http://10.0.2.2:3000)
 * Data is lost when the process stops. Production uses src/server.js with MONGODB_URI.
 */
process.env.JWT_SECRET = process.env.JWT_SECRET || 'local-dev-secret-not-for-production';

const { MongoMemoryServer } = require('mongodb-memory-server');

(async () => {
  const mongod = await MongoMemoryServer.create();
  process.env.MONGODB_URI = mongod.getUri('fitforge');
  console.log(`In-memory MongoDB started at ${process.env.MONGODB_URI}`);
  require('./server');
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
