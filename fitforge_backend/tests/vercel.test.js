'use strict';
process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-secret-that-is-long-enough';
process.env.GEMINI_API_KEY = '';

const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const { MongoMemoryServer } = require('mongodb-memory-server');
const request = require('supertest');
const { env } = require('../src/config/env');
const { disconnectDatabase } = require('../src/db/connect');

let mongod;
let handler;

before(async () => {
  mongod = await MongoMemoryServer.create();
  env.mongoUri = mongod.getUri('fitforge');
  handler = require('../api/index');
});

after(async () => {
  await disconnectDatabase();
  await mongod.stop();
});

test('the Vercel handler connects on the first request, seeds the library and serves the API', async () => {
  const root = await request(handler).get('/');
  assert.equal(root.status, 200);
  assert.equal(root.body.name, 'FitForge API');

  const health = await request(handler).get('/health');
  assert.equal(health.status, 200);
  assert.equal(health.body.database, 'connected');

  const reg = await request(handler).post('/api/v1/auth/register')
    .send({ name: 'Vercel User', email: 'vercel@example.com', password: 'secret123' });
  assert.equal(reg.status, 201);

  const exercises = await request(handler).get('/api/v1/exercises').set('Authorization', `Bearer ${reg.body.token}`);
  assert.equal(exercises.status, 200);
  assert.ok(exercises.body.items.length >= 50);
});
