'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const bcrypt = require('bcryptjs');

const dbPath = path.resolve(process.env.DB_PATH || path.join(__dirname, '..', 'data', 'fleet_fuel.db'));
fs.mkdirSync(path.dirname(dbPath), { recursive: true });

const db = new DatabaseSync(dbPath);
db.exec('PRAGMA foreign_keys = ON;');
db.exec('PRAGMA journal_mode = WAL;');

function initSchema() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nom TEXT NOT NULL,
      prenom TEXT NOT NULL,
      adresse TEXT DEFAULT '',
      telephone TEXT DEFAULT '',
      email TEXT NOT NULL UNIQUE COLLATE NOCASE,
      password_hash TEXT NOT NULL,
      role TEXT NOT NULL CHECK(role IN ('gestionnaire', 'conducteur', 'administrateur', 'agent_station')),
      conducteur_id INTEGER NULL,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS stations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nom TEXT NOT NULL,
      ville TEXT NOT NULL,
      adresse TEXT NOT NULL,
      carburants TEXT NOT NULL DEFAULT 'Gasoil, Super',
      contact TEXT DEFAULT '',
      actif INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS conducteurs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nom TEXT NOT NULL,
      prenom TEXT NOT NULL,
      telephone TEXT NOT NULL,
      email TEXT DEFAULT '',
      numero_permis TEXT DEFAULT '',
      updated_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS vehicules (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      immatriculation TEXT NOT NULL UNIQUE COLLATE NOCASE,
      marque_modele TEXT NOT NULL,
      type TEXT NOT NULL CHECK(type IN ('voiture', 'camionnette', 'camion')),
      carburant TEXT NOT NULL,
      capacite_reservoir REAL NOT NULL,
      kilometrage INTEGER NOT NULL DEFAULT 0,
      etat TEXT NOT NULL DEFAULT 'actif' CHECK(etat IN ('actif', 'immobilise', 'maintenance')),
      conducteur_id INTEGER NULL,
      updated_at TEXT NOT NULL DEFAULT (datetime('now')),
      FOREIGN KEY (conducteur_id) REFERENCES conducteurs(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS affectations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      vehicule_id INTEGER NOT NULL,
      conducteur_id INTEGER NOT NULL,
      date_debut TEXT NOT NULL,
      date_fin TEXT NULL,
      notes TEXT DEFAULT '',
      FOREIGN KEY (vehicule_id) REFERENCES vehicules(id) ON DELETE CASCADE,
      FOREIGN KEY (conducteur_id) REFERENCES conducteurs(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS bons_carburant (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      numero_bon TEXT NOT NULL UNIQUE COLLATE NOCASE,
      date_heure TEXT NOT NULL,
      vehicule_id INTEGER NOT NULL,
      conducteur_id INTEGER NOT NULL,
      station_id INTEGER NOT NULL,
      type_carburant TEXT NOT NULL,
      litres REAL NOT NULL,
      prix_unitaire REAL NOT NULL,
      montant REAL NOT NULL,
      kilometrage INTEGER NOT NULL,
      statut TEXT NOT NULL DEFAULT 'en_attente' CHECK(statut IN ('cree', 'en_attente', 'valide', 'rejete')),
      motif_rejet TEXT DEFAULT '',
      nom_image TEXT DEFAULT '',
      created_by_user_id INTEGER NULL,
      updated_at TEXT NOT NULL DEFAULT (datetime('now')),
      FOREIGN KEY (vehicule_id) REFERENCES vehicules(id) ON DELETE RESTRICT,
      FOREIGN KEY (conducteur_id) REFERENCES conducteurs(id) ON DELETE RESTRICT,
      FOREIGN KEY (station_id) REFERENCES stations(id) ON DELETE RESTRICT,
      FOREIGN KEY (created_by_user_id) REFERENCES users(id) ON DELETE SET NULL
    );
  `);
}

function seedIfEmpty() {
  const stationCount = db.prepare('SELECT COUNT(*) AS count FROM stations').get().count;
  if (stationCount === 0) {
    const insertStation = db.prepare(
      'INSERT INTO stations (nom, ville, adresse, carburants, contact, actif) VALUES (?, ?, ?, ?, ?, 1)'
    );
    const defaultStations = [
      ['Station Oasis Thiès', 'Thiès', 'Route de Dakar', 'Gasoil, Super', '33 951 00 00'],
      ['Station Horizon Mbour', 'Mbour', 'Avenue Caroline Faye', 'Gasoil, Super', '33 957 11 22'],
      ['Station Teranga Rufisque', 'Rufisque', 'Route de Bargny', 'Gasoil, Super', '33 836 44 55'],
      ['Station Sahel Diamniadio', 'Diamniadio', 'Sortie Pôle urbain', 'Gasoil, Super', '33 890 12 34'],
      ['Station Baobab Kaolack', 'Kaolack', 'Route de Kaolack Centre', 'Gasoil, Super', '33 941 55 66'],
    ];
    for (const s of defaultStations) insertStation.run(...s);
  }

  const conducteurCount = db.prepare('SELECT COUNT(*) AS count FROM conducteurs').get().count;
  if (conducteurCount === 0) {
    const insertConducteur = db.prepare(
      'INSERT INTO conducteurs (nom, prenom, telephone, email, numero_permis) VALUES (?, ?, ?, ?, ?)'
    );
    insertConducteur.run('Sow', 'Ibrahima', '77 100 10 01', 'ibrahima.sow@flotte.sn', 'SN-TH-2019-00142');
    insertConducteur.run('Fall', 'Moussa', '77 100 10 02', 'moussa.fall@flotte.sn', 'SN-DK-2018-00257');
    insertConducteur.run('Diallo', 'Awa', '77 100 10 03', 'awa.diallo@flotte.sn', 'SN-DK-2021-00363');
  }

  const vehiculeCount = db.prepare('SELECT COUNT(*) AS count FROM vehicules').get().count;
  if (vehiculeCount === 0) {
    const insertVehicule = db.prepare(
      `INSERT INTO vehicules (immatriculation, marque_modele, type, carburant, capacite_reservoir, kilometrage, etat, conducteur_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
    );
    insertVehicule.run('DK-4521-AB', 'Camion Actros', 'camion', 'Gasoil', 400, 184000, 'actif', 1);
    insertVehicule.run('DK-7712-EF', 'Camion Renault', 'camion', 'Gasoil', 350, 251200, 'actif', 2);
    insertVehicule.run('DK-8830-CD', 'Toyota Hilux', 'camionnette', 'Super sans plomb', 80, 96350, 'actif', 3);
    insertVehicule.run('DK-1122-GH', 'Peugeot 3008', 'voiture', 'Gasoil', 53, 42800, 'maintenance', null);

    const insertAffectation = db.prepare(
      'INSERT INTO affectations (vehicule_id, conducteur_id, date_debut, date_fin, notes) VALUES (?, ?, ?, ?, ?)'
    );
    insertAffectation.run(1, 1, '2026-09-01', null, 'Affectation principale trajet Thiès - Dakar');
    insertAffectation.run(2, 2, '2026-09-15', null, 'Affectation logistique Mbour - Kaolack');
    insertAffectation.run(3, 3, '2026-10-01', null, 'Affectation missions terrain Rufisque');
  }

  const userCount = db.prepare('SELECT COUNT(*) AS count FROM users').get().count;
  if (userCount === 0) {
    const insertUser = db.prepare(
      `INSERT INTO users (nom, prenom, adresse, telephone, email, password_hash, role, conducteur_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
    );
    insertUser.run('Ndiaye', 'Amadou', 'Quartier Escale, Thiès', '77 200 00 01', 'gestionnaire@flotte.sn', bcrypt.hashSync('Fleet2026!', 10), 'gestionnaire', null);
    insertUser.run('Sow', 'Ibrahima', 'Médina Fall, Thiès', '77 100 10 01', 'ibrahima.sow@flotte.sn', bcrypt.hashSync('Driver2026!', 10), 'conducteur', 1);
    insertUser.run('Diop', 'Fatou', 'Cité Lamy, Thiès', '77 200 00 99', 'admin@flotte.sn', bcrypt.hashSync('Admin2026!', 10), 'administrateur', null);
    insertUser.run('Sarr', 'Ousmane', 'Route de Dakar, Thiès', '77 300 00 10', 'agent@flotte.sn', bcrypt.hashSync('Agent2026!', 10), 'agent_station', null);
  }

  // Bons historiques (hors tickets d'examen BC-2026-0142, 0157, 0163 pour permettre le scan sans doublon)
  const bonCount = db.prepare('SELECT COUNT(*) AS count FROM bons_carburant').get().count;
  if (bonCount === 0) {
    const insertBon = db.prepare(
      `INSERT INTO bons_carburant (numero_bon, date_heure, vehicule_id, conducteur_id, station_id, type_carburant, litres, prix_unitaire, montant, kilometrage, statut, created_by_user_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
    );
    insertBon.run('BC-2026-0110', '2026-11-18T09:10:00', 1, 1, 1, 'Gasoil', 95.0, 755, 71725, 183650, 'valide', 2);
    insertBon.run('BC-2026-0118', '2026-12-02T11:30:00', 1, 1, 4, 'Gasoil', 110.0, 755, 83050, 184000, 'valide', 2);
    insertBon.run('BC-2026-0122', '2026-11-22T15:05:00', 2, 2, 2, 'Gasoil', 105.0, 755, 79275, 250850, 'valide', 1);
    insertBon.run('BC-2026-0125', '2026-12-05T16:40:00', 2, 2, 5, 'Gasoil', 98.0, 755, 73990, 251200, 'en_attente', 1);
    insertBon.run('BC-2026-0129', '2026-11-28T08:20:00', 3, 3, 3, 'Super sans plomb', 38.0, 990, 37620, 95950, 'valide', 1);
    insertBon.run('BC-2026-0133', '2026-12-08T17:15:00', 3, 3, 3, 'Super sans plomb', 40.0, 990, 39600, 96350, 'rejete', 1);
  }
}

initSchema();
seedIfEmpty();

module.exports = { db, dbPath };
