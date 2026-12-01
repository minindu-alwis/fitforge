'use strict';
const mongoose = require('mongoose');
const syncable = require('./syncable');
const { MUSCLES, EQUIPMENT } = require('./constants');

const exerciseSchema = new mongoose.Schema({
  ...syncable,
  name: { type: String, required: true, trim: true, maxlength: 80 },
  muscle: { type: String, enum: MUSCLES, required: true },
  equipment: { type: String, enum: EQUIPMENT, required: true },
  instructions: { type: String, default: '', maxlength: 1000 },
  isCustom: { type: Boolean, default: false },
}, { _id: false, versionKey: false });

exerciseSchema.index({ ownerId: 1, syncedAt: 1 });

module.exports = mongoose.model('Exercise', exerciseSchema);
