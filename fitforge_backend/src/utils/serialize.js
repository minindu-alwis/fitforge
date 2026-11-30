'use strict';
/** Converts a stored document to the JSON shape the mobile app expects: `id` instead of `_id`, no owner field. */
function toClient(doc) {
  if (!doc) return null;
  const obj = typeof doc.toObject === 'function' ? doc.toObject({ versionKey: false }) : { ...doc };
  const { _id, __v, ownerId, ...rest } = obj;
  return { id: _id, ...rest };
}

/** Escapes user text so it can be used safely inside a RegExp (prevents ReDoS / regex injection). */
function escapeRegex(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

module.exports = { toClient, escapeRegex };
