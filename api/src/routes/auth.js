'use strict';

const express = require('express');
const bcrypt = require('bcryptjs');
const { db } = require('../db');
const { signToken, authenticate } = require('../middleware/auth');

const router = express.Router();

const ALLOWED_ROLES = ['gestionnaire', 'conducteur', 'administrateur', 'agent_station'];

function sanitizeUser(user) {
  return {
    id: user.id,
    nom: user.nom,
    prenom: user.prenom,
    adresse: user.adresse || '',
    telephone: user.telephone || '',
    email: user.email,
    role: user.role,
    conducteur_id: user.conducteur_id || null,
    created_at: user.created_at,
  };
}

// POST /api/auth/register
router.post('/register', (req, res) => {
  const { nom, prenom, adresse = '', telephone = '', email, password, role = 'conducteur' } = req.body || {};

  if (!nom || !prenom || !email || !password) {
    return res.status(400).json({ error: 'Les champs nom, prénom, email et mot de passe sont obligatoires.' });
  }
  if (String(password).length < 6) {
    return res.status(400).json({ error: 'Le mot de passe doit contenir au moins 6 caractères.' });
  }
  const normalizedRole = ALLOWED_ROLES.includes(role) ? role : 'conducteur';
  const normalizedEmail = String(email).trim().toLowerCase();

  const existing = db.prepare('SELECT id FROM users WHERE email = ?').get(normalizedEmail);
  if (existing) {
    return res.status(409).json({ error: 'Un compte existe déjà avec cette adresse email.' });
  }

  let conducteurId = null;
  if (normalizedRole === 'conducteur') {
    const existingDriver = db.prepare('SELECT id FROM conducteurs WHERE LOWER(email) = ?').get(normalizedEmail);
    if (existingDriver) {
      conducteurId = existingDriver.id;
    } else {
      const drv = db.prepare(
        'INSERT INTO conducteurs (nom, prenom, telephone, email, numero_permis) VALUES (?, ?, ?, ?, ?)'
      ).run(String(nom).trim(), String(prenom).trim(), String(telephone).trim(), normalizedEmail, '');
      conducteurId = Number(drv.lastInsertRowid);
    }
  }

  const hash = bcrypt.hashSync(String(password), 10);
  const result = db.prepare(
    `INSERT INTO users (nom, prenom, adresse, telephone, email, password_hash, role, conducteur_id)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
  ).run(
    String(nom).trim(),
    String(prenom).trim(),
    String(adresse).trim(),
    String(telephone).trim(),
    normalizedEmail,
    hash,
    normalizedRole,
    conducteurId
  );

  const user = db.prepare('SELECT * FROM users WHERE id = ?').get(Number(result.lastInsertRowid));
  const token = signToken(user);
  return res.status(201).json({ token, user: sanitizeUser(user) });
});

// POST /api/auth/login
router.post('/login', (req, res) => {
  const { email, password } = req.body || {};
  if (!email || !password) {
    return res.status(400).json({ error: 'Veuillez renseigner votre email et votre mot de passe.' });
  }

  const normalizedEmail = String(email).trim().toLowerCase();
  const user = db.prepare('SELECT * FROM users WHERE email = ?').get(normalizedEmail);
  if (!user || !bcrypt.compareSync(String(password), user.password_hash)) {
    return res.status(401).json({ error: 'Identifiants incorrects. Vérifiez votre email et mot de passe.' });
  }

  const token = signToken(user);
  return res.json({ token, user: sanitizeUser(user) });
});

// GET /api/auth/me
router.get('/me', authenticate, (req, res) => {
  const user = db.prepare('SELECT * FROM users WHERE id = ?').get(req.user.sub);
  if (!user) {
    return res.status(404).json({ error: 'Utilisateur introuvable.' });
  }
  return res.json({ user: sanitizeUser(user) });
});

// GET /api/auth/users (administrateur uniquement)
router.get('/users', authenticate, (req, res) => {
  if (!['administrateur', 'gestionnaire'].includes(req.user.role)) {
    return res.status(403).json({ error: 'Accès refusé.' });
  }
  const rows = db.prepare('SELECT * FROM users ORDER BY id ASC').all();
  return res.json(rows.map(sanitizeUser));
});

module.exports = router;
