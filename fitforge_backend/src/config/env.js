'use strict';
require('dotenv').config();

const env = {
  port: Number(process.env.PORT) || 3000,
  nodeEnv: process.env.NODE_ENV || 'development',
  mongoUri: process.env.MONGODB_URI || '',
  jwtSecret: process.env.JWT_SECRET || '',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '30d',
  geminiApiKey: process.env.GEMINI_API_KEY || '',
  geminiModel: process.env.GEMINI_MODEL || 'gemini-3.8-flash',
  // Tried in order when the main model is busy (503/429). Comma-separated; empty disables fallback.
  geminiFallbackModels: (process.env.GEMINI_FALLBACK_MODELS ?? 'gemini-3.6-flash,gemini-3-flash-preview,gemini-3.5-flash')
    .split(',').map((m) => m.trim()).filter(Boolean),
  // Longest wait for one Gemini call, and for the whole request including fallbacks.
  geminiTimeoutMs: Number(process.env.GEMINI_TIMEOUT_MS) || 35000,
  geminiDeadlineMs: Number(process.env.GEMINI_DEADLINE_MS) || 85000,
};

env.isTest = env.nodeEnv === 'test';

function aiMode() {
  return env.geminiApiKey ? 'gemini' : 'mock';
}

function assertProductionConfig() {
  const missing = [];
  if (!env.mongoUri) missing.push('MONGODB_URI');
  if (!env.jwtSecret || env.jwtSecret === 'change-me') missing.push('JWT_SECRET');
  if (missing.length) {
    throw new Error(`Missing required environment variables: ${missing.join(', ')}`);
  }
}

module.exports = { env, aiMode, assertProductionConfig };
