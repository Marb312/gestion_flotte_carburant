'use strict';

const express = require('express');
const { db } = require('../db');
const { authenticate } = require('../middleware/auth');

const router = express.Router();

// POST /api/sync/push — Reçoit les bons saisis hors ligne depuis SQLite mobile
router.post('/push', authenticate, (req, res) => {
  const { bons = [] } = req.body || {};
  if (!Array.isArray(bons)) {
    return res.status(400).json({ error: 'Format invalide : le tableau bons est attendu.' });
  }

  const synced = [];
  const skipped = [];
  const errors = [];

  for (const bon of bons) {
    try {
      const numero = String(bon.numero_bon || '').trim().toUpperCase();
      if (!numero) {
        errors.push({ numero_bon: bon.numero_bon, reason: 'Numéro de bon manquant' });
        continue;
      }

      const existing = db.prepare('SELECT id, statut FROM bons_carburant WHERE numero_bon = ?').get(numero);
      if (existing) {
        skipped.push({ numero_bon: numero, server_id: existing.id, statut: existing.statut, reason: 'Déjà présent sur le serveur' });
        continue;
      }

      // Résoudre véhicule par immatriculation ou id
      let vehicule = bon.immatriculation
        ? db.prepare('SELECT * FROM vehicules WHERE immatriculation = ?').get(String(bon.immatriculation).trim().toUpperCase())
        : null;
      if (!vehicule && bon.vehicule_id) {
        vehicule = db.prepare('SELECT * FROM vehicules WHERE id = ?').get(Number(bon.vehicule_id));
      }
      if (!vehicule) {
        errors.push({ numero_bon: numero, reason: `Véhicule introuvable (${bon.immatriculation || bon.vehicule_id})` });
        continue;
      }

      // Résoudre station par nom ou id
      let station = bon.station_nom
        ? db.prepare('SELECT * FROM stations WHERE LOWER(nom) = LOWER(?)').get(String(bon.station_nom).trim())
        : null;
      if (!station && bon.station_id) {
        station = db.prepare('SELECT * FROM stations WHERE id = ?').get(Number(bon.station_id));
      }
      if (!station) {
        errors.push({ numero_bon: numero, reason: `Station introuvable (${bon.station_nom || bon.station_id})` });
        continue;
      }

      // Résoudre conducteur par id ou email
      let conducteur = bon.conducteur_email
        ? db.prepare('SELECT * FROM conducteurs WHERE LOWER(email) = LOWER(?)').get(String(bon.conducteur_email).trim())
        : null;
      if (!conducteur && bon.conducteur_id) {
        conducteur = db.prepare('SELECT * FROM conducteurs WHERE id = ?').get(Number(bon.conducteur_id));
      }
      if (!conducteur) {
        conducteur = db.prepare('SELECT * FROM conducteurs ORDER BY id ASC LIMIT 1').get();
      }

      const result = db.prepare(
        `INSERT INTO bons_carburant
           (numero_bon, date_heure, vehicule_id, conducteur_id, station_id, type_carburant, litres, prix_unitaire, montant, kilometrage, statut, motif_rejet, nom_image, created_by_user_id, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, datetime('now'))`
      ).run(
        numero,
        bon.date_heure,
        vehicule.id,
        conducteur.id,
        station.id,
        bon.type_carburant || 'Gasoil',
        Number(bon.litres),
        Number(bon.prix_unitaire),
        Number(bon.montant),
        Number(bon.kilometrage),
        ['cree', 'en_attente', 'valide', 'rejete'].includes(bon.statut) ? bon.statut : 'en_attente',
        bon.motif_rejet || '',
        bon.nom_image || '',
        req.user.sub
      );

      if (Number(bon.kilometrage) > Number(vehicule.kilometrage)) {
        db.prepare("UPDATE vehicules SET kilometrage = ?, updated_at = datetime('now') WHERE id = ?").run(
          Number(bon.kilometrage),
          vehicule.id
        );
      }

      synced.push({ numero_bon: numero, server_id: Number(result.lastInsertRowid) });
    } catch (err) {
      errors.push({ numero_bon: bon.numero_bon, reason: err.message });
    }
  }

  return res.json({ synced, skipped, errors, server_time: new Date().toISOString() });
});

// GET /api/sync/pull — Renvoie l'état consolidé pour mise à jour de SQLite mobile
router.get('/pull', authenticate, (req, res) => {
  const stations = db.prepare('SELECT * FROM stations ORDER BY id ASC').all();
  const conducteurs = db.prepare('SELECT * FROM conducteurs ORDER BY id ASC').all();
  const vehicules = db.prepare('SELECT * FROM vehicules ORDER BY id ASC').all();
  const affectations = db.prepare('SELECT * FROM affectations ORDER BY id ASC').all();

  const bons = req.user.role === 'conducteur' && req.user.conducteur_id
    ? db.prepare('SELECT * FROM bons_carburant WHERE conducteur_id = ? ORDER BY date_heure DESC').all(req.user.conducteur_id)
    : db.prepare('SELECT * FROM bons_carburant ORDER BY date_heure DESC').all();

  return res.json({
    server_time: new Date().toISOString(),
    stations,
    conducteurs,
    vehicules,
    affectations,
    bons,
  });
});

// GET /api/sync/stats — Statistiques rapides côté serveur
router.get('/stats', authenticate, (req, res) => {
  const vehicules = db.prepare("SELECT COUNT(*) AS total, SUM(CASE WHEN etat = 'actif' THEN 1 ELSE 0 END) AS actifs FROM vehicules").get();
  const conducteurs = db.prepare('SELECT COUNT(*) AS total FROM conducteurs').get();
  const totauxBons = db.prepare('SELECT COUNT(*) AS total, COALESCE(SUM(litres), 0) AS litres, COALESCE(SUM(montant), 0) AS montant FROM bons_carburant').get();
  return res.json({
    vehicules_total: vehicules.total,
    vehicules_actifs: vehicules.actifs || 0,
    conducteurs_total: conducteurs.total,
    bons_total: totauxBons.total,
    total_litres: totauxBons.litres,
    total_montant: totauxBons.montant,
  });
});

module.exports = router;
