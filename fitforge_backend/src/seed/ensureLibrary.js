'use strict';
const Exercise = require('../models/Exercise');
const library = require('./exerciseLibrary');

/** Inserts any missing built-in exercises. Safe to run on every start (idempotent). */
async function ensureBuiltInExercises() {
  const now = new Date();
  const ops = library.map(({ id, ...rest }) => ({
    updateOne: {
      filter: { _id: id },
      update: {
        $setOnInsert: {
          _id: id, ...rest, ownerId: null, isCustom: false, updatedAt: now, syncedAt: now, deletedAt: null,
        },
      },
      upsert: true,
    },
  }));
  const result = await Exercise.bulkWrite(ops, { ordered: false });
  return result.upsertedCount;
}

module.exports = { ensureBuiltInExercises };
