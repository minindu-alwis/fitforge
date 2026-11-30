'use strict';
const ApiError = require('../utils/ApiError');
const { toClient } = require('../utils/serialize');

/**
 * Shared data-access logic for every collection the phone can edit offline (plans, sessions,
 * custom exercises). It implements the server side of the sync protocol:
 *
 *  - Ids are chosen by the phone, so create and update are both "put this version of record X".
 *  - Conflicts are resolved with last-write-wins on the phone's `updatedAt`. If the server
 *    already holds a newer version, the write is refused with 409 and the newer copy is returned,
 *    so the phone can replace its local copy.
 *  - Deletes are soft (a `deletedAt` tombstone) so that other devices learn about them on pull.
 *  - `syncedAt` is always the server clock and is what GET /sync uses as its cursor.
 */
function createSyncableRepository(Model, { label, sharedOwners = false }) {
  const ownerFilter = (ownerId) => (sharedOwners ? { ownerId: { $in: [ownerId, null] } } : { ownerId });

  async function findOwned(ownerId, id) {
    const doc = await Model.findOne({ _id: id }).lean();
    if (!doc) return null;
    if (doc.ownerId !== ownerId) {
      // Built-in exercises (ownerId null) are readable by everyone but editable by nobody.
      if (sharedOwners && doc.ownerId === null) return { doc, readOnly: true };
      throw ApiError.notFound(label); // never reveal that another user's record exists
    }
    return { doc, readOnly: false };
  }

  async function list(ownerId, extraFilter = {}, { sort = { updatedAt: -1 }, limit } = {}) {
    let query = Model.find({ ...ownerFilter(ownerId), deletedAt: null, ...extraFilter }).sort(sort);
    if (limit) query = query.limit(limit);
    return (await query.lean()).map(toClient);
  }

  async function get(ownerId, id) {
    const found = await findOwned(ownerId, id);
    if (!found || found.doc.deletedAt) throw ApiError.notFound(label);
    return toClient(found.doc);
  }

  /** Creates or replaces a record. Returns { item, created }. */
  async function put(ownerId, id, data) {
    const found = await findOwned(ownerId, id);
    if (found?.readOnly) throw ApiError.forbidden(`Built-in ${label.toLowerCase()}s cannot be changed`);
    const existing = found?.doc;

    if (existing && existing.updatedAt > data.updatedAt) {
      throw ApiError.conflict(`A newer version of this ${label.toLowerCase()} exists on the server`, toClient(existing));
    }

    const now = new Date();
    const record = {
      ...data,
      _id: id,
      ownerId,
      syncedAt: now,
      deletedAt: null, // a newer edit after a delete brings the record back (last write wins)
      createdAt: existing?.createdAt ?? data.createdAt ?? now,
    };
    delete record.id;

    const doc = new Model(record);
    await doc.validate();
    await Model.replaceOne({ _id: id }, doc.toObject(), { upsert: true });
    return { item: toClient(doc), created: !existing };
  }

  /** Soft-deletes a record. `deletedAt` is the phone's time of the delete (defaults to now). */
  async function remove(ownerId, id, deletedAt = new Date()) {
    const found = await findOwned(ownerId, id);
    if (!found) throw ApiError.notFound(label);
    if (found.readOnly) throw ApiError.forbidden(`Built-in ${label.toLowerCase()}s cannot be deleted`);
    const existing = found.doc;
    if (existing.deletedAt) return; // already deleted: DELETE is idempotent
    if (existing.updatedAt > deletedAt) {
      throw ApiError.conflict(`This ${label.toLowerCase()} was changed after you deleted it`, toClient(existing));
    }
    await Model.updateOne({ _id: id }, { deletedAt, updatedAt: deletedAt, syncedAt: new Date() });
  }

  /** Everything (including tombstones) that changed on the server after `since`. */
  async function changesSince(ownerId, since) {
    const filter = { ...ownerFilter(ownerId) };
    if (since) filter.syncedAt = { $gt: since };
    return (await Model.find(filter).sort({ syncedAt: 1 }).lean()).map(toClient);
  }

  async function removeAllFor(ownerId) {
    await Model.deleteMany({ ownerId });
  }

  return { list, get, put, remove, changesSince, removeAllFor };
}

module.exports = createSyncableRepository;
