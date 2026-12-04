'use strict';
const bcrypt = require('bcryptjs');
const User = require('../models/User');
const repos = require('../services/repositories');
const { signToken } = require('../middleware/auth');
const ApiError = require('../utils/ApiError');

const BCRYPT_ROUNDS = 10;

async function register(req, res) {
  const { name, email, password, profile } = req.valid.body;
  if (await User.exists({ email })) {
    throw new ApiError(409, 'EMAIL_TAKEN', 'An account with this email already exists');
  }
  const passwordHash = await bcrypt.hash(password, BCRYPT_ROUNDS);
  const user = await User.create({ name, email, passwordHash, profile });
  res.status(201).json({ token: signToken(user._id.toString()), user: user.toClient() });
}

async function login(req, res) {
  const { email, password } = req.valid.body;
  const user = await User.findOne({ email }).select('+passwordHash');
  // Same message for "no such user" and "wrong password", so emails cannot be discovered.
  if (!user || !(await bcrypt.compare(password, user.passwordHash))) {
    throw new ApiError(401, 'INVALID_CREDENTIALS', 'Email or password is incorrect');
  }
  res.json({ token: signToken(user._id.toString()), user: user.toClient() });
}

async function me(req, res) {
  const user = await User.findById(req.userId);
  if (!user) throw ApiError.notFound('User');
  res.json({ user: user.toClient() });
}

async function updateMe(req, res) {
  const { name, profile } = req.valid.body;
  const user = await User.findById(req.userId);
  if (!user) throw ApiError.notFound('User');
  if (name !== undefined) user.name = name;
  if (profile) Object.assign(user.profile, profile);
  await user.save();
  res.json({ user: user.toClient() });
}

async function deleteMe(req, res) {
  await Promise.all([
    repos.plans.removeAllFor(req.userId),
    repos.sessions.removeAllFor(req.userId),
    repos.exercises.removeAllFor(req.userId),
  ]);
  await User.deleteOne({ _id: req.userId });
  res.status(204).end();
}

module.exports = { register, login, me, updateMe, deleteMe };
