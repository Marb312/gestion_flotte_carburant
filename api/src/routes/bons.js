'use strict';

const express = require('express');
const { db } = require('../db');
const { authenticate, requireRoles } = require('../middleware/auth');

const router = express.Router();

function isDuplicateBon(payload, excludeId = null) {
  const byNumber = excludeId
    ? db.prepare('SELECT id FROM bons_carburant WHERE numero_bon = ? AND id != ?').get(payload.numero_bon, excludeId)
    : db.prepare('SELECT id FROM bons_carburant WHERE numero_bon = ?').get(payload.numero_bon);
  if (byNumber) return true;

  const byData = excludeId
    ? db.prepare(
        `SELECT id FROM bons_carburant
         WHERE vehicule_id = ? AND station_id = ? AND substr(date_heure, 1, 16) = substr(?, 1, 16)
           AND abs(litres - ?) < 0.01 AND abs(montant - ?) < 1 AND id != ?`
      ).get(payload.vehicule_id, payload.station_id, payload.date_heure, payload.litres, payload.montant, excludeId)
    : db.prepare(
        `SELECT id FROM bons_carburant
         WHERE vehicule_id = ? AND station_id = ? AND substr(date_heure, 1, 16) = substr(?, 1, 16)
           AND abs(litres - ?) < 0.01 AND abs(montant - ?) < 1`
      ).get(payload.vehicule_id, payload.station_id, payload.date_heure, payload.litres, payload.montant);
  return Boolean(byData);
}

// GET /api/bons
router.get('/', authenticate, (req, res) => {
  const { q, statut, vehicule_id, conducteur_id, station_id, date_debut, date_fin } = req.query;
  const where = [];
  const params = [];

  if (req.user.role === 'conducteur' && req.user.conducteur_id) {
    where.push('b.conducteur_id = ?');
    params.push(req.user.conducteur_id);
  } else if (conducteur_id) {
    where.push('b.conducteur_id = ?');
    params.push(Number(conducteur_id));
  }

  if (statut) {
    where.push('b.statut = ?');
    params.push(String(statut));
  }
  if (vehicule_id) {
    where.push('b.vehicule_id = ?');
    params.push(Number(vehicule_id));
  }
  if (station_id) {
    where.push('b.station_id = ?');
    params.push(Number(station_id));
  }
  if (date_debut) {
    where.push('date(b.date_heure) >= date(?)');
    params.push(String(date_debut));
  }
  if (date_fin) {
    where.push('date(b.date_heure) <= date(?)');
    params.push(String(date_fin));
  }
  if (q) {
    const like = `%${String(q).trim()}%`;
    where.push('(b.numero_bon LIKE ? OR v.immatriculation LIKE ? OR c.nom LIKE ? OR c.prenom LIKE ? OR s.nom LIKE ?)');
    params.push(like, like, like, like, like);
  }

  const sql = `
    SELECT b.*,
           v.immatriculation AS vehicule_immatriculation,
           v.marque_modele AS vehicule_marque_modele,
           v.type AS vehicule_type,
           c.nom AS conducteur_nom,
           c.prenom AS conducteur_prenom,
           s.nom AS station_nom,
           s.ville AS station_ville
    FROM bons_carburant b
    JOIN vehicules v ON v.id = b.vehicule_id
    JOIN conducteurs c ON c.id = b.conducteur_id
    JOIN stations s ON s.id = b.station_id
    ${where.length ? `WHERE ${where.join(' AND ')}` : ''}
    ORDER BY b.date_heure DESC, b.id DESC
  `;
  return res.json(db.prepare(sql).all(...params));
});

// POST /api/bons
router.post('/', authenticate, (req, res) => {
  const {
    numero_bon,
    date_heure,
    vehicule_id,
    conducteur_id,
    station_id,
    type_carburant,
    litres,
    prix_unitaire,
    montant,
    kilometrage,
    statut = 'en_attente',
    nom_image = '',
  } = req.body || {};

  if (!numero_bon || !date_heure || !vehicule_id || !conducteur_id || !station_id || !type_carburant || litres == null || prix_unitaire == null || montant == null || kilometrage == null) {
    return res.status(400).json({ error: 'Tous les champs du bon de carburant sont obligatoires.' });
  }

  const vehicule = db.prepare('SELECT * FROM vehicules WHERE id = ?').get(Number(vehicule_id));
  if (!vehicule) return res.status(404).json({ error: 'Véhicule sélectionné introuvable.' });

  if (Number(litres) <= 0 || Number(prix_unitaire) <= 0 || Number(montant) <= 0) {
    return res.status(400).json({ error: 'Les litres, le prix unitaire et le montant doivent être positifs.' });
  }
  if (Number(litres) > Number(vehicule.capacite_reservoir)) {
    return res.status(400).json({
      error: `Quantité invalide : ${litres} L dépasse la capacité du réservoir (${vehicule.capacite_reservoir} L).`,
    });
  }
  const expectedAmount = Number(litres) * Number(prix_unitaire);
  const tolerance = Math.max(50, expectedAmount * 0.02);
  if (Math.abs(Number(montant) - expectedAmount) > tolerance) {
    return res.status(400).json({
      error: `Incohérence de montant : ${montant} FCFA != ${Math.round(expectedAmount)} FCFA (${litres} × ${prix_unitaire}).`,
    });
  }

  const normalizedPayload = {
    numero_bon: String(numero_bon).trim().toUpperCase(),
    date_heure: String(date_heure).trim(),
    vehicule_id: Number(vehicule_id),
    conducteur_id: Number(conducteur_id),
    station_id: Number(station_id),
    litres: Number(litres),
    montant: Number(montant),
  };

  if (isDuplicateBon(normalizedPayload)) {
    return res.status(409).json({ error: `Doublon détecté : le bon ${normalizedPayload.numero_bon} existe déjà.` });
  }

  const safeStatut = ['gestionnaire', 'administrateur'].includes(req.user.role)
    ? (['cree', 'en_attente', 'valide', 'rejete'].includes(statut) ? statut : 'en_attente')
    : 'en_attente';

  const result = db.prepare(
    `INSERT INTO bons_carburant
       (numero_bon, date_heure, vehicule_id, conducteur_id, station_id, type_carburant, litres, prix_unitaire, montant, kilometrage, statut, nom_image, created_by_user_id, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, datetime('now'))`
  ).run(
    normalizedPayload.numero_bon,
    normalizedPayload.date_heure,
    normalizedPayload.vehicule_id,
    normalizedPayload.conducteur_id,
    normalizedPayload.station_id,
    String(type_carburant).trim(),
    Number(litres),
    Number(prix_unitaire),
    Number(montant),
    Number(kilometrage),
    safeStatut,
    String(nom_image).trim(),
    req.user.sub
  );

  if (Number(kilometrage) > Number(vehicule.kilometrage)) {
    db.prepare("UPDATE vehicules SET kilometrage = ?, updated_at = datetime('now') WHERE id = ?").run(
      Number(kilometrage),
      vehicule.id
    );
  }

  return res.status(201).json(db.prepare('SELECT * FROM bons_carburant WHERE id = ?').get(Number(result.lastInsertRowid)));
});

// PATCH /api/bons/:id/statut (gestionnaire / administrateur)
router.patch('/:id/statut', authenticate, requireRoles('gestionnaire', 'administrateur'), (req, res) => {
  const id = Number(req.params.id);
  const { statut, motif_rejet = '' } = req.body || {};
  if (!['cree', 'en_attente', 'valide', 'rejete'].includes(statut)) {
    return res.status(400).json({ error: 'Statut invalide.' });
  }
  const existing = db.prepare('SELECT * FROM bons_carburant WHERE id = ?').get(id);
  if (!existing) return res.status(404).json({ error: 'Bon de carburant introuvable.' });

  db.prepare("UPDATE bons_carburant SET statut = ?, motif_rejet = ?, updated_at = datetime('now') WHERE id = ?")
    .run(statut, String(motif_rejet).trim(), id);
  return res.json(db.prepare('SELECT * FROM bons_carburant WHERE id = ?').get(id));
});

// DELETE /api/bons/:id
router.delete('/:id', authenticate, (req, res) => {
  const id = Number(req.params.id);
  const existing = db.prepare('SELECT * FROM bons_carburant WHERE id = ?').get(id);
  if (!existing) return res.status(404).json({ error: 'Bon de carburant introuvable.' });

  if (req.user.role === 'conducteur' && existing.conducteur_id !== req.user.conducteur_id) {
    return res.status(403).json({ error: 'Vous ne pouvez supprimer que vos propres bons.' });
  }
  db.prepare('DELETE FROM bons_carburant WHERE id = ?').run(id);
  return res.status(204).send();
});

module.exports = router;
