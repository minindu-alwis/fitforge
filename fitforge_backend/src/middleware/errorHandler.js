'use strict';
const mongoose = require('mongoose');
const ApiError = require('../utils/ApiError');
const { env } = require('../config/env');

function notFound(req, res, next) {
  next(new ApiError(404, 'ROUTE_NOT_FOUND', `No route for ${req.method} ${req.originalUrl}`));
}

/** Turns every error into the same JSON shape: { error: { code, message, details? } }. */
// eslint-disable-next-line no-unused-vars
function errorHandler(err, req, res, next) {
  let apiErr = err;

  if (!(err instanceof ApiError)) {
    if (err.type === 'entity.parse.failed') {
      apiErr = new ApiError(400, 'INVALID_JSON', 'Request body is not valid JSON');
    } else if (err.type === 'entity.too.large') {
      apiErr = new ApiError(413, 'PAYLOAD_TOO_LARGE', 'Request body is too large');
    } else if (err instanceof mongoose.Error.ValidationError) {
      const details = Object.values(err.errors).map((e) => ({ field: e.path, message: e.message }));
      apiErr = ApiError.badRequest('Some fields are invalid', details);
    } else if (err instanceof mongoose.Error.CastError) {
      apiErr = ApiError.badRequest(`Invalid value for ${err.path}`);
    } else if (err.code === 11000) {
      apiErr = new ApiError(409, 'DUPLICATE', 'This item already exists');
    } else {
      if (!env.isTest) console.error(err);
      apiErr = new ApiError(500, 'INTERNAL_ERROR', 'Something went wrong on the server');
    }
  }

  const body = { error: { code: apiErr.code, message: apiErr.message } };
  if (apiErr.details !== undefined) body.error.details = apiErr.details;
  res.status(apiErr.status).json(body);
}

module.exports = { notFound, errorHandler };
