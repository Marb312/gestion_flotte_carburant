'use strict';

require('dotenv').config();
const express = require('express');
const cors = require('cors');
const { dbPath } = require('./db');

const authRoutes = require('./routes/auth');
const stationRoutes = require('./routes/stations');
const conducteurRoutes = require('./routes/conducteurs');
const vehiculeRoutes = require('./routes/vehicules');
const bonRoutes = require('./routes/bons');
const syncRoutes = require('./routes/sync');

const app = express();
const PORT = Number(process.env.PORT || 3000);
const HOST = process.env.HOST || '0.0.0.0';

app.use(cors({ origin: process.env.CORS_ORIGIN || '*' }));
app.use(express.json({ limit: '5mb' }));

// Health check public
app.get('/api/health', (_req, res) => {
  res.json({
    status: 'ok',
    service: 'FleetFuel API REST (UIDT Thiès)',
    timestamp: new Date().toISOString(),
  });
});

app.use('/api/auth', authRoutes);
app.use('/api/stations', stationRoutes);
app.use('/api/conducteurs', conducteurRoutes);
app.use('/api/vehicules', vehiculeRoutes);
app.use('/api/bons', bonRoutes);
app.use('/api/sync', syncRoutes);

// 404
app.use((_req, res) => {
  res.status(404).json({ error: 'Point de terminaison introuvable.' });
});

// Global error handler
app.use((err, _req, res, _next) => {
  console.error('[API ERROR]', err);
  res.status(500).json({ error: 'Erreur interne du serveur.' });
});

app.listen(PORT, HOST, () => {
  console.log(`FleetFuel API REST démarrée sur http://${HOST}:${PORT}`);
  console.log(`Base SQLite serveur : ${dbPath}`);
});
