'use strict';
const {
  describe, test, before, after,
} = require('node:test');
const assert = require('node:assert/strict');
const {
  startDb, stopDb, api, newUser, samplePlan, sampleSession, assertSubset,
} = require('./helpers');

before(startDb);
after(stopDb);

describe('health and errors', () => {
  test('GET /health reports the database and AI mode', async () => {
    const res = await api().get('/health');
    assert.equal(res.status, 200);
    assertSubset(res.body, { status: 'ok', database: 'connected', aiMode: 'mock' });
  });

  test('unknown route returns a JSON 404', async () => {
    const res = await api().get('/api/v1/nope');
    assert.equal(res.status, 404);
    assert.equal(res.body.error.code, 'ROUTE_NOT_FOUND');
  });

  test('malformed JSON returns 400 INVALID_JSON', async () => {
    const res = await api().post('/api/v1/auth/login').set('Content-Type', 'application/json').send('{"email":');
    assert.equal(res.status, 400);
    assert.equal(res.body.error.code, 'INVALID_JSON');
  });
});

describe('auth', () => {
  test('register validates input and lists every invalid field', async () => {
    const res = await api().post('/api/v1/auth/register').send({ name: 'A', email: 'not-an-email', password: 'short' });
    assert.equal(res.status, 400);
    const fields = res.body.error.details.map((d) => d.field);
    for (const f of ['name', 'email', 'password']) assert.ok(fields.includes(f), `missing ${f}`);
  });

  test('register, login and /me', async () => {
    const reg = await api().post('/api/v1/auth/register').send({ name: 'Minindu', email: 'M@Example.com', password: 'lift2026' });
    assert.equal(reg.status, 201);
    assert.equal(reg.body.user.email, 'm@example.com');
    assert.equal(reg.body.user.passwordHash, undefined);

    const dup = await api().post('/api/v1/auth/register').send({ name: 'Other', email: 'm@example.com', password: 'lift2026' });
    assert.equal(dup.status, 409);
    assert.equal(dup.body.error.code, 'EMAIL_TAKEN');

    const bad = await api().post('/api/v1/auth/login').send({ email: 'm@example.com', password: 'wrong999' });
    assert.equal(bad.status, 401);
    assert.equal(bad.body.error.code, 'INVALID_CREDENTIALS');

    const login = await api().post('/api/v1/auth/login').send({ email: 'm@example.com', password: 'lift2026' });
    assert.equal(login.status, 200);
    const me = await api().get('/api/v1/auth/me').set('Authorization', `Bearer ${login.body.token}`);
    assert.equal(me.body.user.name, 'Minindu');
  });

  test('protected routes reject missing and invalid tokens', async () => {
    assert.equal((await api().get('/api/v1/plans')).status, 401);
    assert.equal((await api().get('/api/v1/plans').set('Authorization', 'Bearer abc')).status, 401);
  });

  test('PUT /auth/me updates the profile', async () => {
    const { auth } = await newUser();
    const res = await api().put('/api/v1/auth/me').set(auth).send({ profile: { goal: 'strength', weeklyTarget: 4, equipment: ['barbell'] } });
    assert.equal(res.status, 200);
    assertSubset(res.body.user.profile, { goal: 'strength', weeklyTarget: 4, equipment: ['barbell'] });
  });

  test('DELETE /auth/me removes the account and its data', async () => {
    const { auth } = await newUser();
    await api().post('/api/v1/plans').set(auth).send(samplePlan({ id: 'plan-delete-me' }));
    assert.equal((await api().delete('/api/v1/auth/me').set(auth)).status, 204);
    assert.equal((await api().get('/api/v1/plans').set(auth)).status, 401);
  });
});

describe('plans CRUD', () => {
  test('POST, GET, PUT and DELETE a plan', async () => {
    const { auth } = await newUser();
    const created = await api().post('/api/v1/plans').set(auth).send(samplePlan({ id: 'plan-a' }));
    assert.equal(created.status, 201);
    assert.equal(created.headers.location, '/api/v1/plans/plan-a');
    assertSubset(created.body.item, { id: 'plan-a', name: 'Push Pull Legs', source: 'manual' });

    const list = await api().get('/api/v1/plans?q=push').set(auth);
    assert.equal(list.body.items.length, 1);

    const updated = await api().put('/api/v1/plans/plan-a').set(auth).send(samplePlan({ name: 'PPL v2', updatedAt: '2026-12-02T10:00:00.000Z' }));
    assert.equal(updated.status, 200);
    assert.equal(updated.body.item.name, 'PPL v2');

    assert.equal((await api().delete('/api/v1/plans/plan-a?updatedAt=2026-12-03T00:00:00.000Z').set(auth)).status, 204);
    assert.equal((await api().get('/api/v1/plans/plan-a').set(auth)).status, 404);
    assert.equal((await api().delete('/api/v1/plans/plan-a?updatedAt=2026-12-03T00:00:00.000Z').set(auth)).status, 204); // idempotent
  });

  test('retrying the same POST does not create a duplicate', async () => {
    const { auth } = await newUser();
    const body = samplePlan({ id: 'plan-retry' });
    assert.equal((await api().post('/api/v1/plans').set(auth).send(body)).status, 201);
    assert.equal((await api().post('/api/v1/plans').set(auth).send(body)).status, 200);
    assert.equal((await api().get('/api/v1/plans').set(auth)).body.items.length, 1);
  });

  test('validation rejects a plan with repsMax below repsMin', async () => {
    const { auth } = await newUser();
    const plan = samplePlan();
    plan.days[0].exercises[0].repsMax = 4;
    const res = await api().post('/api/v1/plans').set(auth).send(plan);
    assert.equal(res.status, 400);
    assert.equal(res.body.error.details[0].field, 'days.0.exercises.0.repsMax');
  });

  test('an older edit is refused with 409 and the newer server copy', async () => {
    const { auth } = await newUser();
    await api().put('/api/v1/plans/plan-c').set(auth).send(samplePlan({ name: 'Newer', updatedAt: '2026-12-05T10:00:00.000Z' }));
    const stale = await api().put('/api/v1/plans/plan-c').set(auth).send(samplePlan({ name: 'Older', updatedAt: '2026-12-04T10:00:00.000Z' }));
    assert.equal(stale.status, 409);
    assert.equal(stale.body.error.code, 'CONFLICT');
    assert.equal(stale.body.error.details.current.name, 'Newer');
  });

  test("users cannot see or change each other's plans", async () => {
    const a = await newUser();
    const b = await newUser();
    await api().post('/api/v1/plans').set(a.auth).send(samplePlan({ id: 'plan-private' }));
    assert.equal((await api().get('/api/v1/plans/plan-private').set(b.auth)).status, 404);
    assert.equal((await api().put('/api/v1/plans/plan-private').set(b.auth).send(samplePlan())).status, 404);
    assert.equal((await api().delete('/api/v1/plans/plan-private').set(b.auth)).status, 404);
  });
});

describe('exercises', () => {
  test('lists built-in exercises with search and muscle filter', async () => {
    const { auth } = await newUser();
    const res = await api().get('/api/v1/exercises?q=press&muscle=chest').set(auth);
    assert.equal(res.status, 200);
    assert.ok(res.body.items.length > 1);
    assert.ok(res.body.items.every((e) => e.muscle === 'chest'));
  });

  test('custom exercise CRUD, built-ins are read-only', async () => {
    const { auth } = await newUser();
    const body = { id: 'my-ex', name: 'Landmine Press', muscle: 'shoulders', equipment: 'barbell', updatedAt: '2026-12-01T00:00:00.000Z' };
    const created = await api().post('/api/v1/exercises').set(auth).send(body);
    assert.equal(created.status, 201);
    assert.equal(created.body.item.isCustom, true);

    const builtInEdit = await api().put('/api/v1/exercises/ex-bench-press').set(auth).send({ ...body, name: 'Hacked' });
    assert.equal(builtInEdit.status, 403);
    assert.equal((await api().delete('/api/v1/exercises/ex-bench-press').set(auth)).status, 403);
    assert.equal((await api().delete('/api/v1/exercises/my-ex?updatedAt=2026-12-02T00:00:00.000Z').set(auth)).status, 204);
  });
});

describe('sessions', () => {
  test('create, filter by date range and update', async () => {
    const { auth } = await newUser();
    await api().post('/api/v1/sessions').set(auth).send(sampleSession({ id: 's1' }));
    await api().post('/api/v1/sessions').set(auth).send(sampleSession({ id: 's2', startedAt: '2026-11-20T07:00:00.000Z', endedAt: null }));

    const ranged = await api().get('/api/v1/sessions?from=2026-11-30T00:00:00.000Z&to=2026-12-31T00:00:00.000Z').set(auth);
    assert.deepEqual(ranged.body.items.map((s) => s.id), ['s1']);

    const upd = await api().put('/api/v1/sessions/s1').set(auth).send(sampleSession({ effort: 8, updatedAt: '2026-12-01T09:00:00.000Z' }));
    assert.equal(upd.body.item.effort, 8);
  });

  test('rejects endedAt before startedAt', async () => {
    const { auth } = await newUser();
    const res = await api().post('/api/v1/sessions').set(auth).send(sampleSession({ endedAt: '2026-12-01T06:00:00.000Z' }));
    assert.equal(res.status, 400);
  });
});

describe('sync', () => {
  test('pull returns changes after the cursor, including deletions', async () => {
    const { auth } = await newUser();
    const first = await api().get('/api/v1/sync').set(auth);
    assert.ok(first.body.exercises.length > 40); // built-in library on the first sync
    const cursor = first.body.serverTime;

    await api().post('/api/v1/plans').set(auth).send(samplePlan({ id: 'plan-sync' }));
    await api().post('/api/v1/sessions').set(auth).send(sampleSession({ id: 'sess-sync' }));
    await api().delete('/api/v1/sessions/sess-sync?updatedAt=2026-12-01T09:00:00.000Z').set(auth);

    const second = await api().get(`/api/v1/sync?since=${encodeURIComponent(cursor)}`).set(auth);
    assert.equal(second.body.exercises.length, 0);
    assert.deepEqual(second.body.plans.map((p) => p.id), ['plan-sync']);
    assertSubset(second.body.sessions[0], { id: 'sess-sync', deletedAt: '2026-12-01T09:00:00.000Z' });
  });

  test('a delete older than the latest edit is refused', async () => {
    const { auth } = await newUser();
    await api().post('/api/v1/plans').set(auth).send(samplePlan({ id: 'plan-d', updatedAt: '2026-12-03T00:00:00.000Z' }));
    const res = await api().delete('/api/v1/plans/plan-d?updatedAt=2026-12-02T00:00:00.000Z').set(auth);
    assert.equal(res.status, 409);
  });
});

describe('AI coach (mock mode)', () => {
  test('returns a draft plan that uses only allowed equipment', async () => {
    const { auth } = await newUser();
    const res = await api().post('/api/v1/ai/plan').set(auth).send({
      goal: 'hypertrophy', experience: 'beginner', daysPerWeek: 3, minutesPerSession: 45, equipment: ['dumbbell'],
    });
    assert.equal(res.status, 200);
    assert.equal(res.body.meta.mode, 'mock');
    assert.equal(res.body.plan.days.length, 3);
    assert.equal(res.body.plan.source, 'ai');
    const ids = res.body.plan.days.flatMap((d) => d.exercises.map((e) => e.exerciseId));
    assert.ok(!ids.includes('ex-bench-press'), 'barbell exercise should not be used');
  });

  test('validates the request', async () => {
    const { auth } = await newUser();
    const res = await api().post('/api/v1/ai/plan').set(auth).send({ goal: 'flying', daysPerWeek: 9 });
    assert.equal(res.status, 400);
  });
});
