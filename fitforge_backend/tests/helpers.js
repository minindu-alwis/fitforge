'use strict';
process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-secret-that-is-long-enough';
process.env.GEMINI_API_KEY = '';

const { MongoMemoryServer } = require('mongodb-memory-server');
const request = require('supertest');
const { connectDatabase, disconnectDatabase } = require('../src/db/connect');
const { ensureBuiltInExercises } = require('../src/seed/ensureLibrary');
const { createApp } = require('../src/app');

let mongod;

async function startDb() {
  mongod = await MongoMemoryServer.create();
  await connectDatabase(mongod.getUri());
  await ensureBuiltInExercises();
}

async function stopDb() {
  await disconnectDatabase();
  if (mongod) await mongod.stop();
}

const app = createApp();
const api = () => request(app);

let counter = 0;
async function newUser(overrides = {}) {
  counter += 1;
  const body = { name: 'Test User', email: `user${counter}@example.com`, password: 'secret123', ...overrides };
  const res = await api().post('/api/v1/auth/register').send(body);
  if (res.status !== 201) throw new Error(`register failed: ${res.status} ${JSON.stringify(res.body)}`);
  return { token: res.body.token, user: res.body.user, auth: { Authorization: `Bearer ${res.body.token}` } };
}

function samplePlan(overrides = {}) {
  return {
    name: 'Push Pull Legs',
    goal: 'hypertrophy',
    notes: '',
    days: [{
      id: 'day-1',
      name: 'Push',
      focus: 'chest, shoulders',
      exercises: [{
        exerciseId: 'ex-bench-press', exerciseName: 'Barbell Bench Press', muscle: 'chest', sets: 4, repsMin: 8, repsMax: 12, restSeconds: 90,
      }],
    }],
    updatedAt: '2026-12-01T10:00:00.000Z',
    ...overrides,
  };
}

function sampleSession(overrides = {}) {
  return {
    title: 'Push day',
    startedAt: '2026-12-01T07:00:00.000Z',
    endedAt: '2026-12-01T08:00:00.000Z',
    sets: [{
      id: 'set-1', exerciseId: 'ex-bench-press', exerciseName: 'Barbell Bench Press', muscle: 'chest', order: 0, reps: 10, weightKg: 60,
    }],
    updatedAt: '2026-12-01T08:00:00.000Z',
    ...overrides,
  };
}

/** Asserts that every key in `expected` has the same value in `actual` (extra keys are ignored). */
function assertSubset(actual, expected) {
  const assert = require('node:assert/strict');
  for (const [key, value] of Object.entries(expected)) {
    assert.deepEqual(actual[key], value, `field "${key}"`);
  }
}

module.exports = {
  startDb, stopDb, api, newUser, samplePlan, sampleSession, assertSubset,
};
