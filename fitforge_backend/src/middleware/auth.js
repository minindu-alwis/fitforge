'use strict';
const jwt = require('jsonwebtoken');
const { env } = require('../config/env');
const User = require('../models/User');
const ApiError = require('../utils/ApiError');

function signToken(userId) {
  return jwt.sign({ sub: userId }, env.jwtSecret, { expiresIn: env.jwtExpiresIn });
}

/** Requires a valid "Authorization: Bearer <JWT>" header and puts the user id on req.userId. */
async function requireAuth(req, res, next) {
  try {
    const header = req.get('authorization') || '';
    const [scheme, token] = header.split(' ');
    if (scheme !== 'Bearer' || !token) throw ApiError.unauthorized();

    let payload;
    try {
      payload = jwt.verify(token, env.jwtSecret);
    } catch (err) {
      throw ApiError.unauthorized(err.name === 'TokenExpiredError' ? 'Session expired, please log in again' : 'Invalid token');
    }
    // A token can outlive its account (for example after "Delete account"), so check the user still exists.
    if (!(await User.exists({ _id: payload.sub }))) throw ApiError.unauthorized('Account no longer exists');

    req.userId = payload.sub;
    return next();
  } catch (err) {
    return next(err);
  }
}

module.exports = { signToken, requireAuth };
