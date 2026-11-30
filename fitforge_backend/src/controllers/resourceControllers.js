'use strict';
const repos = require('../services/repositories');
const createCrudController = require('./crudController');
const { escapeRegex } = require('../utils/serialize');

const exercises = createCrudController(repos.exercises, {
  buildFilter: ({ q, muscle, equipment }) => ({
    ...(q && { name: { $regex: escapeRegex(q), $options: 'i' } }),
    ...(muscle && { muscle }),
    ...(equipment && { equipment }),
  }),
  listOptions: () => ({ sort: { name: 1 } }),
  prepare: (body) => ({ ...body, isCustom: true }),
});

const plans = createCrudController(repos.plans, {
  buildFilter: ({ q }) => (q ? { name: { $regex: escapeRegex(q), $options: 'i' } } : {}),
});

const sessions = createCrudController(repos.sessions, {
  buildFilter: ({ from, to }) => {
    if (!from && !to) return {};
    return { startedAt: { ...(from && { $gte: from }), ...(to && { $lte: to }) } };
  },
  listOptions: ({ limit }) => ({ sort: { startedAt: -1 }, limit }),
});

module.exports = { exercises, plans, sessions };
