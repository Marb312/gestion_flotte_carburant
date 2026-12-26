'use strict';

const express = require('express');
const { db } = require('../db');
const { authenticate, requireRoles } = require('../middleware/auth');

const router = express.Router();

// GET /api/stations
router.get('/', authenticate, (req, res) => {
  const includeInactive = req.query.all === 'true';
  const rows = includeInactive
    ? db.prepare('SELECT * FROM stations ORDER BY nom ASC').all()
    : db.prepare('SELECT * FROM stations WHERE actif = 1 ORDER BY nom ASC').all();
  return res.json(rows);
});

// GET /api/stations/:id
router.get('/:id', authenticate, (req, res) => {
  const station = db.prepare('SELECT * FROM stations WHERE id = ?').get(Number(req.params.id));
  if (!station) return res.status(404).json({ error: 'Station introuvable.' });
  return res.json(station);
});

// POST /api/stations
router.post('/', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const { nom, ville, adresse, carburants = 'Gasoil, Super', contact = '', actif = 1 } = req.body || {};
  if (!nom || !ville || !adresse) {
    return res.status(400).json({ error: 'Les champs nom, ville et adresse sont obligatoires.' });
  }
  const result = db.prepare(
    `INSERT INTO stations (nom, ville, adresse, carburants, contact, actif, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, datetime('now'))`
  ).run(String(nom).trim(), String(ville).trim(), String(adresse).trim(), String(carburants).trim(), String(contact).trim(), actif ? 1 : 0);
  const created = db.prepare('SELECT * FROM stations WHERE id = ?').get(Number(result.lastInsertRowid));
  return res.status(201).json(created);
});

// PUT /api/stations/:id
router.put('/:id', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const id = Number(req.params.id);
  const existing = db.prepare('SELECT * FROM stations WHERE id = ?').get(id);
  if (!existing) return res.status(404).json({ error: 'Station introuvable.' });

  const {
    nom = existing.nom,
    ville = existing.ville,
    adresse = existing.adresse,
    carburants = existing.carburants,
    contact = existing.contact,
    actif = existing.actif,
  } = req.body || {};

  db.prepare(
    `UPDATE stations SET nom = ?, ville = ?, adresse = ?, carburants = ?, contact = ?, actif = ?, updated_at = datetime('now')
     WHERE id = ?`
  ).run(String(nom).trim(), String(ville).trim(), String(adresse).trim(), String(carburants).trim(), String(contact).trim(), actif ? 1 : 0, id);

  return res.json(db.prepare('SELECT * FROM stations WHERE id = ?').get(id));
});

// PATCH /api/stations/:id/toggle
router.patch('/:id/toggle', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const id = Number(req.params.id);
  const existing = db.prepare('SELECT * FROM stations WHERE id = ?').get(id);
  if (!existing) return res.status(404).json({ error: 'Station introuvable.' });
  const nextState = existing.actif ? 0 : 1;
  db.prepare("UPDATE stations SET actif = ?, updated_at = datetime('now') WHERE id = ?").run(nextState, id);
  return res.json(db.prepare('SELECT * FROM stations WHERE id = ?').get(id));
});

module.exports = router;
