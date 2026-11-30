'use strict';
const repos = require('../services/repositories');

/**
 * GET /sync?since=<serverTime from the previous pull>
 * Returns every record (including deletions) that changed on the server after `since`.
 * `serverTime` is read BEFORE the queries, so a write that lands while we are reading will be
 * picked up by the next pull instead of being skipped.
 */
async function pull(req, res) {
  const serverTime = new Date();
  const since = req.valid.query.since;
  const [exercises, plans, sessions] = await Promise.all([
    repos.exercises.changesSince(req.userId, since),
    repos.plans.changesSince(req.userId, since),
    repos.sessions.changesSince(req.userId, since),
  ]);
  res.json({ serverTime: serverTime.toISOString(), exercises, plans, sessions });
}

module.exports = { pull };
