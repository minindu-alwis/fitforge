'use strict';
process.env.NODE_ENV = 'test';
process.env.GEMINI_API_KEY = 'fake-key-for-tests';

const { test, afterEach, mock } = require('node:test');
const assert = require('node:assert/strict');
const { generatePlan } = require('../src/services/aiCoach');
const library = require('../src/seed/exerciseLibrary');

const input = {
  goal: 'strength', experience: 'intermediate', daysPerWeek: 2, minutesPerSession: 60, equipment: ['barbell'], focus: '', limitations: '',
};

const realFetch = global.fetch;
function mockGemini(text, status = 200) {
  global.fetch = mock.fn(async () => ({
    ok: status >= 200 && status < 300,
    status,
    json: async () => ({ candidates: [{ content: { parts: [{ text }] } }] }),
    text: async () => text,
  }));
}

afterEach(() => { global.fetch = realFetch; });

test('maps Gemini exercise names onto library ids and warns about unknown ones', async () => {
  mockGemini(JSON.stringify({
    name: 'Strength Base',
    summary: 'Add 2.5 kg when all sets hit 5 reps.',
    days: [{
      name: 'Day A',
      focus: 'squat',
      exercises: [
        { name: 'Barbell Back Squat', sets: 5, repsMin: 3, repsMax: 5, restSeconds: 180 },
        { name: 'deadlift', sets: '3', repsMin: 3, repsMax: 5 },
        { name: 'Zercher Squat', sets: 3, repsMin: 5, repsMax: 5 },
      ],
    }],
  }));
  const result = await generatePlan(input, library);
  assert.equal(global.fetch.mock.callCount(), 1);
  assert.equal(global.fetch.mock.calls[0].arguments[1].headers['x-goog-api-key'], 'fake-key-for-tests');
  assert.equal(result.meta.mode, 'gemini');
  assert.deepEqual(result.plan.days[0].exercises.map((e) => e.exerciseId), ['ex-back-squat', 'ex-deadlift']);
  assert.match(result.meta.warnings[0], /Zercher Squat/);
});

test('strips code fences around the JSON', async () => {
  mockGemini('```json\n{"name":"Fenced","days":[{"name":"A","exercises":[{"name":"Deadlift","sets":3,"repsMin":5,"repsMax":5}]}]}\n```');
  const result = await generatePlan(input, library);
  assert.equal(result.plan.name, 'Fenced');
});

test('unreadable output becomes 502 AI_BAD_RESPONSE', async () => {
  mockGemini('Sorry, I cannot help with that.');
  await assert.rejects(generatePlan(input, library), { status: 502, code: 'AI_BAD_RESPONSE' });
});

test('wrong JSON shape becomes 502 AI_BAD_RESPONSE', async () => {
  mockGemini('{"plan": "three days of squats"}');
  await assert.rejects(generatePlan(input, library), { status: 502, code: 'AI_BAD_RESPONSE' });
});

const modelOf = (call) => call.arguments[0].match(/models\/([^:]+):/)[1];

test('Gemini rate limit becomes 503 AI_BUSY after trying every model', async () => {
  mockGemini('quota', 429);
  await assert.rejects(generatePlan(input, library), { status: 503, code: 'AI_BUSY' });
  assert.deepEqual(global.fetch.mock.calls.map(modelOf), ['gemini-3.8-flash', 'gemini-3.6-flash', 'gemini-3-flash-preview', 'gemini-3.5-flash']);
});

test('Gemini "high demand" 503 becomes AI_BUSY after trying every model', async () => {
  mockGemini('This model is currently experiencing high demand.', 503);
  await assert.rejects(generatePlan(input, library), { status: 503, code: 'AI_BUSY' });
  assert.equal(global.fetch.mock.callCount(), 4);
});

test('a busy main model falls back to the next model and reports which one answered', async () => {
  const good = JSON.stringify({ name: 'Retry plan', days: [{ name: 'A', exercises: [{ name: 'Deadlift', sets: 3, repsMin: 5, repsMax: 5 }] }] });
  let calls = 0;
  global.fetch = mock.fn(async () => {
    calls += 1;
    if (calls === 1) return { ok: false, status: 503, json: async () => ({}), text: async () => 'busy' };
    return { ok: true, status: 200, json: async () => ({ candidates: [{ content: { parts: [{ text: good }] } }] }), text: async () => good };
  });
  const result = await generatePlan(input, library);
  assert.equal(result.plan.name, 'Retry plan');
  assert.equal(calls, 2);
  assert.equal(modelOf(global.fetch.mock.calls[1]), 'gemini-3.6-flash');
  assert.equal(result.meta.model, 'gemini-3.6-flash');
});

test('a timeout on the main model still tries the fallback model', async () => {
  const good = JSON.stringify({ name: 'After timeout', days: [{ name: 'A', exercises: [{ name: 'Deadlift', sets: 3, repsMin: 5, repsMax: 5 }] }] });
  let calls = 0;
  global.fetch = mock.fn(async () => {
    calls += 1;
    if (calls === 1) { const e = new Error('aborted'); e.name = 'AbortError'; throw e; }
    return { ok: true, status: 200, json: async () => ({ candidates: [{ content: { parts: [{ text: good }] } }] }), text: async () => good };
  });
  const result = await generatePlan(input, library);
  assert.equal(result.plan.name, 'After timeout');
  assert.equal(result.meta.model, 'gemini-3.6-flash');
});

test('network failure on every model becomes 503 AI_UNAVAILABLE', async () => {
  global.fetch = mock.fn(async () => { throw new TypeError('fetch failed'); });
  await assert.rejects(generatePlan(input, library), { status: 503, code: 'AI_UNAVAILABLE' });
});
