'use strict';
const { z } = require('zod');
const { MUSCLES, EQUIPMENT, GOALS, EXPERIENCE } = require('../models/constants');

/** An ISO-8601 timestamp sent by the phone, turned into a Date. */
const isoDate = z.iso.datetime({ offset: true }).transform((s) => new Date(s));
const id = z.string().trim().min(1).max(64).regex(/^[A-Za-z0-9_-]+$/, 'Only letters, digits, - and _ are allowed');
const text = (max) => z.string().trim().max(max);

// ---------- auth ----------
const profile = z.object({
  goal: z.enum(GOALS),
  experience: z.enum(EXPERIENCE),
  weeklyTarget: z.number().int().min(1).max(7),
  units: z.enum(['kg', 'lb']),
  bodyWeightKg: z.number().min(20).max(400).nullable(),
  equipment: z.array(z.enum(EQUIPMENT)).min(1).max(EQUIPMENT.length),
}).partial();

const register = z.object({
  name: text(60).min(2, 'Name must be at least 2 characters'),
  email: z.email('Enter a valid email address').transform((e) => e.toLowerCase()),
  password: z.string().min(8, 'Password must be at least 8 characters').max(128)
    .regex(/[A-Za-z]/, 'Password must contain a letter')
    .regex(/[0-9]/, 'Password must contain a number'),
  profile: profile.optional(),
});

const login = z.object({
  email: z.email('Enter a valid email address').transform((e) => e.toLowerCase()),
  password: z.string().min(1, 'Password is required').max(128),
});

const updateMe = z.object({
  name: text(60).min(2).optional(),
  profile: profile.optional(),
}).refine((v) => v.name !== undefined || v.profile !== undefined, 'Nothing to update');

// ---------- exercises ----------
const exerciseBody = z.object({
  id: id.optional(),
  name: text(80).min(2, 'Exercise name must be at least 2 characters'),
  muscle: z.enum(MUSCLES),
  equipment: z.enum(EQUIPMENT),
  instructions: text(1000).default(''),
  updatedAt: isoDate,
});

const exerciseQuery = z.object({
  q: text(60).optional(),
  muscle: z.enum(MUSCLES).optional(),
  equipment: z.enum(EQUIPMENT).optional(),
});

// ---------- plans ----------
const planExercise = z.object({
  exerciseId: id,
  exerciseName: text(80).min(1),
  muscle: z.enum(MUSCLES),
  sets: z.number().int().min(1).max(10),
  repsMin: z.number().int().min(1).max(100),
  repsMax: z.number().int().min(1).max(100),
  restSeconds: z.number().int().min(0).max(600).default(90),
  notes: text(200).default(''),
}).refine((e) => e.repsMax >= e.repsMin, { message: 'repsMax must be greater than or equal to repsMin', path: ['repsMax'] });

const planDay = z.object({
  id,
  name: text(40).min(1, 'Day name is required'),
  focus: text(80).default(''),
  exercises: z.array(planExercise).max(15),
});

const planBody = z.object({
  id: id.optional(),
  name: text(60).min(2, 'Plan name must be at least 2 characters'),
  goal: z.enum(GOALS).default('general_fitness'),
  notes: text(500).default(''),
  source: z.enum(['manual', 'ai']).default('manual'),
  isActive: z.boolean().default(false),
  days: z.array(planDay).min(1, 'A plan needs at least one day').max(7),
  createdAt: isoDate.optional(),
  updatedAt: isoDate,
});

const planQuery = z.object({ q: text(60).optional() });

// ---------- sessions ----------
const sessionSet = z.object({
  id,
  exerciseId: id,
  exerciseName: text(80).min(1),
  muscle: z.enum(MUSCLES),
  order: z.number().int().min(0),
  reps: z.number().int().min(0).max(200),
  weightKg: z.number().min(0).max(1000),
  completed: z.boolean().default(true),
});

const sessionBody = z.object({
  id: id.optional(),
  title: text(60).min(1, 'Title is required'),
  planId: id.nullable().default(null),
  planDayId: id.nullable().default(null),
  startedAt: isoDate,
  endedAt: isoDate.nullable().default(null),
  notes: text(500).default(''),
  effort: z.number().int().min(1).max(10).nullable().default(null),
  sets: z.array(sessionSet).max(200),
  updatedAt: isoDate,
}).refine((s) => !s.endedAt || s.endedAt >= s.startedAt, { message: 'endedAt cannot be before startedAt', path: ['endedAt'] });

const sessionQuery = z.object({
  from: isoDate.optional(),
  to: isoDate.optional(),
  limit: z.coerce.number().int().min(1).max(500).optional(),
});

// ---------- shared ----------
const idParam = z.object({ id });
const deleteQuery = z.object({ updatedAt: isoDate.optional() });
const syncQuery = z.object({ since: isoDate.optional() });

// ---------- AI ----------
const aiPlanRequest = z.object({
  goal: z.enum(GOALS),
  experience: z.enum(EXPERIENCE),
  daysPerWeek: z.number().int().min(2).max(6),
  minutesPerSession: z.number().int().min(20).max(120),
  equipment: z.array(z.enum(EQUIPMENT)).min(1),
  focus: text(200).default(''),
  limitations: text(200).default(''),
});

module.exports = {
  register, login, updateMe,
  exerciseBody, exerciseQuery,
  planBody, planQuery,
  sessionBody, sessionQuery,
  idParam, deleteQuery, syncQuery,
  aiPlanRequest,
};
