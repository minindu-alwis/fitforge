'use strict';
const ApiError = require('../utils/ApiError');

/**
 * Validates req.body / req.query / req.params against Zod schemas.
 * The parsed, typed values are stored on req.valid so controllers never touch raw input.
 */
function validate(schemas) {
  return (req, res, next) => {
    req.valid = req.valid || {};
    for (const part of ['params', 'query', 'body']) {
      const schema = schemas[part];
      if (!schema) continue;
      const result = schema.safeParse(req[part] ?? {});
      if (!result.success) {
        const details = result.error.issues.map((i) => ({ field: i.path.join('.') || part, message: i.message }));
        return next(ApiError.badRequest('Some fields are invalid', details));
      }
      req.valid[part] = result.data;
    }
    return next();
  };
}

module.exports = validate;
