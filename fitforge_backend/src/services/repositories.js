'use strict';
const createSyncableRepository = require('./syncableRepository');
const Exercise = require('../models/Exercise');
const Plan = require('../models/Plan');
const Session = require('../models/Session');

module.exports = {
  exercises: createSyncableRepository(Exercise, { label: 'Exercise', sharedOwners: true }),
  plans: createSyncableRepository(Plan, { label: 'Plan' }),
  sessions: createSyncableRepository(Session, { label: 'Session' }),
};
