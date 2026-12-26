'use strict';

const express = require('express');
const { db } = require('../db');
const { authenticate, requireRoles } = require('../middleware/auth');

const router = express.Router();

// GET /api/vehicules
router.get('/', authenticate, (req, res) => {
  const q = String(req.query.q || '').trim();
  const baseSql = `
    SELECT v.*, c.nom AS conducteur_nom, c.prenom AS conducteur_prenom
    FROM vehicules v
    LEFT JOIN conducteurs c ON c.id = v.conducteur_id
  `;
  if (q) {
    const like = `%${q}%`;
    return res.json(
      db.prepare(`${baseSql} WHERE v.immatriculation LIKE ? OR v.marque_modele LIKE ? OR c.nom LIKE ? OR c.prenom LIKE ? ORDER BY v.immatriculation ASC`)
        .all(like, like, like, like)
    );
  }
  return res.json(db.prepare(`${baseSql} ORDER BY v.immatriculation ASC`).all());
});

// GET /api/vehicules/:id (avec historique des affectations et des pleins)
router.get('/:id', authenticate, (req, res) => {
  const id = Number(req.params.id);
  const vehicule = db.prepare(
    `SELECT v.*, c.nom AS conducteur_nom, c.prenom AS conducteur_prenom
     FROM vehicules v LEFT JOIN conducteurs c ON c.id = v.conducteur_id
     WHERE v.id = ?`
  ).get(id);
  if (!vehicule) return res.status(404).json({ error: 'Véhicule introuvable.' });

  const affectations = db.prepare(
    `SELECT a.*, c.nom AS conducteur_nom, c.prenom AS conducteur_prenom
     FROM affectations a JOIN conducteurs c ON c.id = a.conducteur_id
     WHERE a.vehicule_id = ? ORDER BY a.date_debut DESC, a.id DESC`
  ).all(id);

  const bons = db.prepare(
    `SELECT b.*, s.nom AS station_nom, c.nom AS conducteur_nom, c.prenom AS conducteur_prenom
     FROM bons_carburant b
     JOIN stations s ON s.id = b.station_id
     JOIN conducteurs c ON c.id = b.conducteur_id
     WHERE b.vehicule_id = ? ORDER BY b.date_heure DESC`
  ).all(id);

  return res.json({ vehicule, affectations, bons });
});

// POST /api/vehicules
router.post('/', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const { immatriculation, marque_modele, type, carburant, capacite_reservoir, kilometrage = 0, etat = 'actif', conducteur_id = null } = req.body || {};
  if (!immatriculation || !marque_modele || !type || !carburant || !capacite_reservoir) {
    return res.status(400).json({ error: 'Champs obligatoires manquants pour le véhicule.' });
  }
  const plate = String(immatriculation).trim().toUpperCase();
  const duplicate = db.prepare('SELECT id FROM vehicules WHERE immatriculation = ?').get(plate);
  if (duplicate) {
    return res.status(409).json({ error: 'Un véhicule possède déjà cette immatriculation.' });
  }

  const result = db.prepare(
    `INSERT INTO vehicules (immatriculation, marque_modele, type, carburant, capacite_reservoir, kilometrage, etat, conducteur_id, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, datetime('now'))`
  ).run(plate, String(marque_modele).trim(), type, String(carburant).trim(), Number(capacite_reservoir), Number(kilometrage), etat, conducteur_id || null);

  const newId = Number(result.lastInsertRowid);
  if (conducteur_id) {
    db.prepare(
      "INSERT INTO affectations (vehicule_id, conducteur_id, date_debut, date_fin, notes) VALUES (?, ?, date('now'), null, ?)"
    ).run(newId, Number(conducteur_id), 'Affectation initiale');
  }
  return res.status(201).json(db.prepare('SELECT * FROM vehicules WHERE id = ?').get(newId));
});

// PUT /api/vehicules/:id
router.put('/:id', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const id = Number(req.params.id);
  const existing = db.prepare('SELECT * FROM vehicules WHERE id = ?').get(id);
  if (!existing) return res.status(404).json({ error: 'Véhicule introuvable.' });

  const {
    immatriculation = existing.immatriculation,
    marque_modele = existing.marque_modele,
    type = existing.type,
    carburant = existing.carburant,
    capacite_reservoir = existing.capacite_reservoir,
    kilometrage = existing.kilometrage,
    etat = existing.etat,
    conducteur_id = existing.conducteur_id,
  } = req.body || {};

  const plate = String(immatriculation).trim().toUpperCase();
  const duplicate = db.prepare('SELECT id FROM vehicules WHERE immatriculation = ? AND id != ?').get(plate, id);
  if (duplicate) {
    return res.status(409).json({ error: 'Cette immatriculation est déjà attribuée à un autre véhicule.' });
  }

  db.prepare(
    `UPDATE vehicules
     SET immatriculation = ?, marque_modele = ?, type = ?, carburant = ?, capacite_reservoir = ?,
         kilometrage = ?, etat = ?, conducteur_id = ?, updated_at = datetime('now')
     WHERE id = ?`
  ).run(plate, String(marque_modele).trim(), type, String(carburant).trim(), Number(capacite_reservoir), Number(kilometrage), etat, conducteur_id || null, id);

  if (conducteur_id !== existing.conducteur_id) {
    db.prepare("UPDATE affectations SET date_fin = date('now') WHERE vehicule_id = ? AND date_fin IS NULL").run(id);
    if (conducteur_id) {
      db.prepare("INSERT INTO affectations (vehicule_id, conducteur_id, date_debut, date_fin, notes) VALUES (?, ?, date('now'), null, ?)").run(
        id,
        Number(conducteur_id),
        'Changement d’affectation'
      );
    }
  }

  return res.json(db.prepare('SELECT * FROM vehicules WHERE id = ?').get(id));
});

// DELETE /api/vehicules/:id
router.delete('/:id', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const id = Number(req.params.id);
  const bonRef = db.prepare('SELECT COUNT(*) AS count FROM bons_carburant WHERE vehicule_id = ?').get(id).count;
  if (bonRef > 0) {
    return res.status(409).json({ error: 'Impossible de supprimer un véhicule lié à des bons de carburant.' });
  }
  const result = db.prepare('DELETE FROM vehicules WHERE id = ?').run(id);
  if (result.changes === 0) return res.status(404).json({ error: 'Véhicule introuvable.' });
  return res.status(204).send();
});

module.exports = router;
