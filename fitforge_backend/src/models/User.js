'use strict';
const mongoose = require('mongoose');
const { GOALS, EXPERIENCE, EQUIPMENT } = require('./constants');

const profileSchema = new mongoose.Schema({
  goal: { type: String, enum: GOALS, default: 'general_fitness' },
  experience: { type: String, enum: EXPERIENCE, default: 'beginner' },
  weeklyTarget: { type: Number, min: 1, max: 7, default: 3 },
  units: { type: String, enum: ['kg', 'lb'], default: 'kg' },
  bodyWeightKg: { type: Number, min: 20, max: 400, default: null },
  equipment: { type: [{ type: String, enum: EQUIPMENT }], default: ['bodyweight', 'dumbbell'] },
}, { _id: false });

const userSchema = new mongoose.Schema({
  email: { type: String, required: true, unique: true, lowercase: true, trim: true },
  passwordHash: { type: String, required: true, select: false },
  name: { type: String, required: true, trim: true, maxlength: 60 },
  profile: { type: profileSchema, default: () => ({}) },
}, { timestamps: true });

userSchema.methods.toClient = function toClient() {
  return {
    id: this._id.toString(),
    email: this.email,
    name: this.name,
    profile: this.profile.toObject ? this.profile.toObject() : this.profile,
    createdAt: this.createdAt,
    updatedAt: this.updatedAt,
  };
};

module.exports = mongoose.model('User', userSchema);
