'use strict';

const express = require('express');
const { db } = require('../db');
const { authenticate, requireRoles } = require('../middleware/auth');

const router = express.Router();

// GET /api/conducteurs
router.get('/', authenticate, (req, res) => {
  const q = String(req.query.q || '').trim();
  if (q) {
    const like = `%${q}%`;
    const rows = db.prepare(
      `SELECT * FROM conducteurs
       WHERE nom LIKE ? OR prenom LIKE ? OR telephone LIKE ? OR email LIKE ? OR numero_permis LIKE ?
       ORDER BY nom ASC, prenom ASC`
    ).all(like, like, like, like, like);
    return res.json(rows);
  }
  return res.json(db.prepare('SELECT * FROM conducteurs ORDER BY nom ASC, prenom ASC').all());
});

// POST /api/conducteurs
router.post('/', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const { nom, prenom, telephone, email = '', numero_permis = '' } = req.body || {};
  if (!nom || !prenom || !telephone) {
    return res.status(400).json({ error: 'Les champs nom, prénom et téléphone sont obligatoires.' });
  }
  const result = db.prepare(
    `INSERT INTO conducteurs (nom, prenom, telephone, email, numero_permis, updated_at)
     VALUES (?, ?, ?, ?, ?, datetime('now'))`
  ).run(String(nom).trim(), String(prenom).trim(), String(telephone).trim(), String(email).trim(), String(numero_permis).trim());
  return res.status(201).json(db.prepare('SELECT * FROM conducteurs WHERE id = ?').get(Number(result.lastInsertRowid)));
});

// PUT /api/conducteurs/:id
router.put('/:id', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const id = Number(req.params.id);
  const existing = db.prepare('SELECT * FROM conducteurs WHERE id = ?').get(id);
  if (!existing) return res.status(404).json({ error: 'Conducteur introuvable.' });

  const {
    nom = existing.nom,
    prenom = existing.prenom,
    telephone = existing.telephone,
    email = existing.email,
    numero_permis = existing.numero_permis,
  } = req.body || {};

  db.prepare(
    `UPDATE conducteurs SET nom = ?, prenom = ?, telephone = ?, email = ?, numero_permis = ?, updated_at = datetime('now')
     WHERE id = ?`
  ).run(String(nom).trim(), String(prenom).trim(), String(telephone).trim(), String(email).trim(), String(numero_permis).trim(), id);
  return res.json(db.prepare('SELECT * FROM conducteurs WHERE id = ?').get(id));
});

// DELETE /api/conducteurs/:id
router.delete('/:id', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const id = Number(req.params.id);
  const bonRef = db.prepare('SELECT COUNT(*) AS count FROM bons_carburant WHERE conducteur_id = ?').get(id).count;
  if (bonRef > 0) {
    return res.status(409).json({ error: 'Impossible de supprimer un conducteur lié à des bons de carburant.' });
  }
  const result = db.prepare('DELETE FROM conducteurs WHERE id = ?').run(id);
  if (result.changes === 0) return res.status(404).json({ error: 'Conducteur introuvable.' });
  return res.status(204).send();
});

module.exports = router;
