'use strict';
const mongoose = require('mongoose');
const syncable = require('./syncable');

const setSchema = new mongoose.Schema({
  id: { type: String, required: true },
  exerciseId: { type: String, required: true },
  exerciseName: { type: String, required: true },
  muscle: { type: String, required: true },
  order: { type: Number, required: true },
  reps: { type: Number, min: 0, max: 200, required: true },
  weightKg: { type: Number, min: 0, max: 1000, required: true },
  completed: { type: Boolean, default: true },
}, { _id: false });

const sessionSchema = new mongoose.Schema({
  ...syncable,
  title: { type: String, required: true, trim: true, maxlength: 60 },
  planId: { type: String, default: null },
  planDayId: { type: String, default: null },
  startedAt: { type: Date, required: true },
  endedAt: { type: Date, default: null },
  notes: { type: String, default: '', maxlength: 500 },
  effort: { type: Number, min: 1, max: 10, default: null },
  sets: { type: [setSchema], default: [] },
}, { _id: false, versionKey: false });

sessionSchema.index({ ownerId: 1, syncedAt: 1 });
sessionSchema.index({ ownerId: 1, startedAt: -1 });

module.exports = mongoose.model('Session', sessionSchema);
