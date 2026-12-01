'use strict';
const repos = require('../services/repositories');
const { generatePlan } = require('../services/aiCoach');

/** POST /ai/plan - returns a draft plan for the user to review. Nothing is saved here. */
async function createPlanDraft(req, res) {
  const library = await repos.exercises.list(req.userId);
  const result = await generatePlan(req.valid.body, library);
  res.json(result);
}

module.exports = { createPlanDraft };
