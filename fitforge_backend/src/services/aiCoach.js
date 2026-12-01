'use strict';
const crypto = require('crypto');
const { z } = require('zod');
const { env, aiMode } = require('../config/env');
const ApiError = require('../utils/ApiError');

/**
 * AI Coach: turns the user's goal, schedule and equipment into a draft weekly plan.
 *
 * The Gemini key lives only on the server. The phone never sees it, and the server checks
 * Gemini's answer against a schema and maps every exercise onto the user's own exercise library
 * before anything is returned. The draft is not saved: the user reviews and edits it in the
 * app and then saves it through the normal POST /plans endpoint.
 */

const GOAL_RULES = {
  strength: { sets: 5, repsMin: 3, repsMax: 6, restSeconds: 180, text: 'heavy compound lifts, 3-6 reps, long rests' },
  hypertrophy: { sets: 4, repsMin: 8, repsMax: 12, restSeconds: 90, text: 'moderate weight, 8-12 reps, 60-120 s rest' },
  fat_loss: { sets: 3, repsMin: 12, repsMax: 15, restSeconds: 45, text: 'circuits or short rests, 12-15 reps, include conditioning' },
  endurance: { sets: 3, repsMin: 15, repsMax: 20, restSeconds: 30, text: 'light loads, 15-20 reps, short rests' },
  general_fitness: { sets: 3, repsMin: 8, repsMax: 12, restSeconds: 75, text: 'balanced full-body training, 8-12 reps' },
};

const SPLITS = {
  2: [['Full Body A', ['quads', 'chest', 'back', 'shoulders', 'abs']], ['Full Body B', ['hamstrings', 'back', 'chest', 'glutes', 'abs']]],
  3: [['Push', ['chest', 'shoulders', 'triceps', 'chest']], ['Pull', ['back', 'back', 'biceps', 'abs']], ['Legs', ['quads', 'hamstrings', 'glutes', 'calves']]],
  4: [['Upper A', ['chest', 'back', 'shoulders', 'biceps', 'triceps']], ['Lower A', ['quads', 'hamstrings', 'glutes', 'calves', 'abs']],
    ['Upper B', ['back', 'chest', 'shoulders', 'triceps', 'biceps']], ['Lower B', ['hamstrings', 'quads', 'glutes', 'abs', 'calves']]],
  5: [['Push', ['chest', 'shoulders', 'triceps', 'chest']], ['Pull', ['back', 'back', 'biceps', 'abs']], ['Legs', ['quads', 'hamstrings', 'glutes', 'calves']],
    ['Upper', ['chest', 'back', 'shoulders', 'biceps', 'triceps']], ['Lower', ['hamstrings', 'quads', 'glutes', 'abs']]],
  6: [['Push A', ['chest', 'shoulders', 'triceps']], ['Pull A', ['back', 'biceps', 'abs']], ['Legs A', ['quads', 'hamstrings', 'calves']],
    ['Push B', ['shoulders', 'chest', 'triceps']], ['Pull B', ['back', 'biceps', 'forearms']], ['Legs B', ['hamstrings', 'glutes', 'quads', 'abs']]],
};

/** Shape we require from Gemini. Anything else is rejected rather than shown to the user. */
const aiResponseSchema = z.object({
  name: z.string().min(2).max(60),
  summary: z.string().max(500).default(''),
  days: z.array(z.object({
    name: z.string().min(1).max(40),
    focus: z.string().max(80).default(''),
    exercises: z.array(z.object({
      name: z.string().min(1).max(80),
      sets: z.coerce.number().int().min(1).max(10),
      repsMin: z.coerce.number().int().min(1).max(100),
      repsMax: z.coerce.number().int().min(1).max(100),
      restSeconds: z.coerce.number().int().min(0).max(600).default(90),
      notes: z.string().max(200).default(''),
    })).min(1).max(12),
  })).min(1).max(7),
});

const normalise = (s) => s.toLowerCase().replace(/[^a-z0-9]/g, '');

function exercisesPerDay(minutes) {
  return Math.max(3, Math.min(7, Math.round(minutes / 12)));
}

function usableLibrary(input, library) {
  const allowed = new Set([...input.equipment, 'bodyweight']);
  return library.filter((e) => allowed.has(e.equipment));
}

/** Maps the exercise names in a raw plan onto library ids; unknown names are dropped with a warning. */
function attachLibrary(raw, library, goal) {
  const byName = new Map(library.map((e) => [normalise(e.name), e]));
  const warnings = [];
  const days = [];

  for (const day of raw.days) {
    const exercises = [];
    for (const ex of day.exercises) {
      const key = normalise(ex.name);
      let match = byName.get(key);
      if (!match) match = library.find((e) => normalise(e.name).includes(key) || key.includes(normalise(e.name)));
      if (!match) {
        warnings.push(`"${ex.name}" is not in your exercise library and was left out.`);
        continue;
      }
      exercises.push({
        exerciseId: match.id,
        exerciseName: match.name,
        muscle: match.muscle,
        sets: ex.sets,
        repsMin: Math.min(ex.repsMin, ex.repsMax),
        repsMax: Math.max(ex.repsMin, ex.repsMax),
        restSeconds: ex.restSeconds,
        notes: ex.notes,
      });
    }
    if (exercises.length) days.push({ id: crypto.randomUUID(), name: day.name, focus: day.focus, exercises });
  }

  if (!days.length) throw new ApiError(502, 'AI_BAD_RESPONSE', 'The AI coach did not return a usable plan. Please try again.');
  return {
    plan: { name: raw.name, goal, notes: raw.summary, source: 'ai', isActive: false, days },
    warnings,
  };
}

/** Rule-based generator used when no Gemini key is configured (and in automated tests). */
function mockPlan(input, library) {
  const rules = GOAL_RULES[input.goal];
  const perDay = exercisesPerDay(input.minutesPerSession);
  const split = SPLITS[input.daysPerWeek];
  const used = new Set();

  const days = split.map(([name, muscles]) => {
    const exercises = [];
    for (let i = 0; exercises.length < perDay && i < perDay * 3; i += 1) {
      const muscle = muscles[i % muscles.length];
      const pick = library.find((e) => e.muscle === muscle && !used.has(`${name}:${e.id}`))
        || library.find((e) => muscles.includes(e.muscle) && !used.has(`${name}:${e.id}`));
      if (!pick) break;
      used.add(`${name}:${pick.id}`);
      exercises.push({ name: pick.name, sets: rules.sets, repsMin: rules.repsMin, repsMax: rules.repsMax, restSeconds: rules.restSeconds, notes: '' });
    }
    return { name, focus: [...new Set(muscles)].join(', '), exercises };
  }).filter((d) => d.exercises.length);

  const goalName = input.goal.replace('_', ' ');
  return {
    name: `${input.daysPerWeek}-day ${goalName} plan`,
    summary: `A ${input.daysPerWeek}-day split for ${goalName} with ${rules.text}. Add weight when you reach the top of the rep range on every set.`,
    days,
  };
}

function buildPrompt(input, library) {
  const rules = GOAL_RULES[input.goal];
  const names = library.map((e) => `${e.name} (${e.muscle}, ${e.equipment})`).join('; ');
  return [
    `Create a ${input.daysPerWeek}-day weekly gym plan as JSON.`,
    `Goal: ${input.goal} (${rules.text}). Experience: ${input.experience}.`,
    `Each session must fit in about ${input.minutesPerSession} minutes, so use ${exercisesPerDay(input.minutesPerSession)} exercises per day.`,
    `Available equipment: ${input.equipment.join(', ')}.`,
    input.focus ? `User focus: ${input.focus}.` : '',
    input.limitations ? `Limitations to respect (avoid exercises that stress these): ${input.limitations}.` : '',
    `Only use exercises from this list, spelled exactly as written: ${names}.`,
    'Return JSON with this exact shape and nothing else:',
    '{"name": string, "summary": string (max 2 sentences, include a progression tip), "days": [{"name": string, "focus": string, "exercises": [{"name": string, "sets": int, "repsMin": int, "repsMax": int, "restSeconds": int, "notes": string}]}]}',
  ].filter(Boolean).join('\n');
}

const SYSTEM_INSTRUCTION = 'You are a careful, certified strength and conditioning coach. You write safe, realistic plans for '
  + 'the equipment the user has. You never give medical advice; if the user mentions an injury you choose gentler exercises.';

const RETRY_DELAY_MS = env.isTest ? 0 : 1500;
const sleep = (ms) => new Promise((resolve) => { setTimeout(resolve, ms); });
const isBusy = (status) => status === 429 || status === 503;

/** One HTTP call to one Gemini model, cut off after `timeoutMs`. */
async function requestGemini(model, prompt, timeoutMs) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': env.geminiApiKey },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: SYSTEM_INSTRUCTION }] },
        contents: [{ role: 'user', parts: [{ text: prompt }] }],
        // Newer Gemini models spend part of the output budget on "thinking", so allow plenty of tokens.
        generationConfig: { responseMimeType: 'application/json', temperature: 0.6, maxOutputTokens: 8192 },
      }),
      signal: controller.signal,
    });
  } catch (err) {
    const timedOut = err.name === 'AbortError';
    throw new ApiError(503, 'AI_UNAVAILABLE', timedOut ? 'The AI coach took too long to answer. Please try again.' : 'Could not reach the AI service.');
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Asks Gemini for a plan. When a model is busy (429 quota / 503 "high demand", which are usually
 * short spikes on Google's side) the next model in the fallback list is tried after a short pause.
 * The whole request has one deadline so the user is never left waiting much more than a minute.
 * Returns the parsed JSON and the name of the model that actually answered.
 */
async function callGemini(prompt) {
  const models = [...new Set([env.geminiModel, ...env.geminiFallbackModels])];
  const deadline = Date.now() + env.geminiDeadlineMs;
  let response;
  let model;

  for (let i = 0; i < models.length; i += 1) {
    const remaining = deadline - Date.now();
    if (remaining < 3000) break;
    if (i > 0) await sleep(RETRY_DELAY_MS);
    model = models[i];
    try {
      response = await requestGemini(model, prompt, Math.min(env.geminiTimeoutMs, remaining));
    } catch (err) {
      // A timeout on one model still leaves time for a faster model if the deadline allows it.
      if (i === models.length - 1 || deadline - Date.now() < 10000) throw err;
      if (!env.isTest) console.warn(`Gemini ${model} timed out, trying the next model`);
      continue;
    }
    if (!isBusy(response.status)) break;
    if (!env.isTest) console.warn(`Gemini ${model} busy (${response.status}), trying the next model`);
  }

  if (!response) {
    throw new ApiError(503, 'AI_UNAVAILABLE', 'The AI coach took too long to answer. Please try again.');
  }
  if (isBusy(response.status)) {
    throw new ApiError(503, 'AI_BUSY', 'The AI coach is busy right now. Please try again in a minute.');
  }
  if (!response.ok) {
    if (!env.isTest) console.error('Gemini error', response.status, await response.text().catch(() => ''));
    throw new ApiError(502, 'AI_UPSTREAM_ERROR', 'The AI service returned an error.');
  }

  const data = await response.json();
  const textOut = data?.candidates?.[0]?.content?.parts?.map((p) => p.text || '').join('') || '';
  try {
    // Some models wrap JSON in ``` fences even in JSON mode; strip them defensively.
    return { raw: JSON.parse(textOut.replace(/^```(?:json)?\s*|\s*```$/g, '')), model };
  } catch {
    throw new ApiError(502, 'AI_BAD_RESPONSE', 'The AI coach returned an answer that could not be read. Please try again.');
  }
}

async function generatePlan(input, fullLibrary) {
  const library = usableLibrary(input, fullLibrary);
  const mode = aiMode();
  const { raw, model } = mode === 'gemini'
    ? await callGemini(buildPrompt(input, library))
    : { raw: mockPlan(input, library), model: 'rule-based' };

  const parsed = aiResponseSchema.safeParse(raw);
  if (!parsed.success) {
    throw new ApiError(502, 'AI_BAD_RESPONSE', 'The AI coach returned a plan in the wrong format. Please try again.');
  }
  const { plan, warnings } = attachLibrary(parsed.data, library, input.goal);
  return { plan, meta: { mode, model, warnings } };
}

module.exports = { generatePlan, mockPlan, buildPrompt, attachLibrary, aiResponseSchema };
