'use strict';
const mongoose = require('mongoose');
const syncable = require('./syncable');
const { GOALS } = require('./constants');

const planExerciseSchema = new mongoose.Schema({
  exerciseId: { type: String, required: true },
  exerciseName: { type: String, required: true },
  muscle: { type: String, required: true },
  sets: { type: Number, min: 1, max: 10, required: true },
  repsMin: { type: Number, min: 1, max: 100, required: true },
  repsMax: { type: Number, min: 1, max: 100, required: true },
  restSeconds: { type: Number, min: 0, max: 600, default: 90 },
  notes: { type: String, default: '', maxlength: 200 },
}, { _id: false });

const planDaySchema = new mongoose.Schema({
  id: { type: String, required: true },
  name: { type: String, required: true, maxlength: 40 },
  focus: { type: String, default: '', maxlength: 80 },
  exercises: { type: [planExerciseSchema], default: [] },
}, { _id: false });

const planSchema = new mongoose.Schema({
  ...syncable,
  name: { type: String, required: true, trim: true, maxlength: 60 },
  goal: { type: String, enum: GOALS, default: 'general_fitness' },
  notes: { type: String, default: '', maxlength: 500 },
  source: { type: String, enum: ['manual', 'ai'], default: 'manual' },
  isActive: { type: Boolean, default: false },
  days: { type: [planDaySchema], default: [] },
  createdAt: { type: Date, required: true },
}, { _id: false, versionKey: false });

planSchema.index({ ownerId: 1, syncedAt: 1 });

module.exports = mongoose.model('Plan', planSchema);
