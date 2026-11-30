'use strict';
const crypto = require('crypto');

/**
 * Builds the five REST handlers for a syncable collection:
 *   GET    /            list            200
 *   GET    /:id         read one        200 | 404
 *   POST   /            create          201 (or 200 if the same id was already stored: safe retry)
 *   PUT    /:id         create/replace  200 | 201 | 409 conflict
 *   DELETE /:id         soft delete     204 | 404 | 409 conflict
 * `buildFilter` turns validated query parameters into a MongoDB filter for the list endpoint.
 */
function createCrudController(repo, { buildFilter = () => ({}), listOptions = () => ({}), prepare = (b) => b } = {}) {
  return {
    async list(req, res) {
      const query = req.valid?.query || {};
      res.json({ items: await repo.list(req.userId, buildFilter(query), listOptions(query)) });
    },

    async get(req, res) {
      res.json({ item: await repo.get(req.userId, req.valid.params.id) });
    },

    async create(req, res) {
      const body = prepare(req.valid.body);
      const id = body.id || crypto.randomUUID();
      const { item, created } = await repo.put(req.userId, id, body);
      res.status(created ? 201 : 200).location(`${req.baseUrl}${req.path}/${id}`).json({ item });
    },

    async update(req, res) {
      const { item, created } = await repo.put(req.userId, req.valid.params.id, prepare(req.valid.body));
      res.status(created ? 201 : 200).json({ item });
    },

    async remove(req, res) {
      await repo.remove(req.userId, req.valid.params.id, req.valid.query?.updatedAt);
      res.status(204).end();
    },
  };
}

module.exports = createCrudController;
