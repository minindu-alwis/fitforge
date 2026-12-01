'use strict';
const express = require('express');
const rateLimit = require('express-rate-limit');
const { env } = require('../config/env');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middleware/validate');
const { requireAuth } = require('../middleware/auth');
const s = require('../validators/schemas');
const auth = require('../controllers/authController');
const resources = require('../controllers/resourceControllers');
const sync = require('../controllers/syncController');
const ai = require('../controllers/aiController');

const router = express.Router();
const h = asyncHandler;

const limitBody = (max, windowMs, keyGenerator) => rateLimit({
  windowMs,
  limit: env.isTest ? 10000 : max,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  ...(keyGenerator && { keyGenerator }),
  handler: (req, res) => res.status(429).json({ error: { code: 'RATE_LIMITED', message: 'Too many requests, please slow down' } }),
});

// ---------- auth ----------
const authLimiter = limitBody(30, 15 * 60 * 1000);
router.post('/auth/register', authLimiter, validate({ body: s.register }), h(auth.register));
router.post('/auth/login', authLimiter, validate({ body: s.login }), h(auth.login));
router.get('/auth/me', requireAuth, h(auth.me));
router.put('/auth/me', requireAuth, validate({ body: s.updateMe }), h(auth.updateMe));
router.delete('/auth/me', requireAuth, h(auth.deleteMe));

// ---------- CRUD resources ----------
function mountCrud(path, controller, bodySchema, querySchema) {
  router.get(path, requireAuth, validate({ query: querySchema }), h(controller.list));
  router.get(`${path}/:id`, requireAuth, validate({ params: s.idParam }), h(controller.get));
  router.post(path, requireAuth, validate({ body: bodySchema }), h(controller.create));
  router.put(`${path}/:id`, requireAuth, validate({ params: s.idParam, body: bodySchema }), h(controller.update));
  router.delete(`${path}/:id`, requireAuth, validate({ params: s.idParam, query: s.deleteQuery }), h(controller.remove));
}
mountCrud('/exercises', resources.exercises, s.exerciseBody, s.exerciseQuery);
mountCrud('/plans', resources.plans, s.planBody, s.planQuery);
mountCrud('/sessions', resources.sessions, s.sessionBody, s.sessionQuery);

// ---------- sync ----------
router.get('/sync', requireAuth, validate({ query: s.syncQuery }), h(sync.pull));

// ---------- AI coach ----------
const aiLimiter = limitBody(15, 60 * 60 * 1000, (req) => req.userId);
router.post('/ai/plan', requireAuth, aiLimiter, validate({ body: s.aiPlanRequest }), h(ai.createPlanDraft));

module.exports = router;
