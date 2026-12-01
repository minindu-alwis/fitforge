'use strict';
const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const morgan = require('morgan');
const mongoose = require('mongoose');
const { env, aiMode } = require('./config/env');
const routes = require('./routes');
const { notFound, errorHandler } = require('./middleware/errorHandler');

function createApp() {
  const app = express();
  app.set('trust proxy', 1); // Vercel puts the app behind one proxy; needed for rate limiting by IP
  app.use(helmet());
  app.use(cors());
  app.use(express.json({ limit: '256kb' }));
  if (!env.isTest) app.use(morgan('dev'));

  // Used by the app's connectivity check and for checking a deployment.
  app.get('/health', (req, res) => {
    res.json({
      status: 'ok',
      database: mongoose.connection.readyState === 1 ? 'connected' : 'disconnected',
      aiMode: aiMode(),
      time: new Date().toISOString(),
    });
  });

  // A short description for anyone who opens the server address in a browser.
  app.get('/', (req, res) => {
    res.json({ name: 'FitForge API', version: '1.0.0', health: '/health', api: '/api/v1' });
  });

  app.use('/api/v1', routes);
  app.use(notFound);
  app.use(errorHandler);
  return app;
}

module.exports = { createApp };
