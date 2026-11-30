'use strict';

/** An error that already knows which HTTP status and error code it maps to. */
class ApiError extends Error {
  constructor(status, code, message, details) {
    super(message);
    this.status = status;
    this.code = code;
    this.details = details;
  }

  static badRequest(message, details) { return new ApiError(400, 'VALIDATION_ERROR', message, details); }

  static unauthorized(message = 'Authentication required') { return new ApiError(401, 'UNAUTHORIZED', message); }

  static forbidden(message = 'You cannot change this item') { return new ApiError(403, 'FORBIDDEN', message); }

  static notFound(what = 'Resource') { return new ApiError(404, 'NOT_FOUND', `${what} not found`); }

  static conflict(message, current) { return new ApiError(409, 'CONFLICT', message, { current }); }
}

module.exports = ApiError;
