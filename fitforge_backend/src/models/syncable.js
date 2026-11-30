'use strict';
/**
 * Fields shared by every record that the phone can create while offline.
 *  - _id       : a UUID made on the phone, so a record keeps the same id before and after sync.
 *  - updatedAt : the phone's clock at the moment of the edit. Used for last-write-wins.
 *  - syncedAt  : the server's clock when the server stored the change. Used as the pull cursor,
 *                so a phone with a wrong clock can never miss someone else's changes.
 *  - deletedAt : a soft-delete "tombstone", so other devices learn that a record was removed.
 */
module.exports = {
  _id: { type: String, required: true },
  ownerId: { type: String, index: true, default: null },
  updatedAt: { type: Date, required: true },
  syncedAt: { type: Date, required: true, index: true },
  deletedAt: { type: Date, default: null },
};
