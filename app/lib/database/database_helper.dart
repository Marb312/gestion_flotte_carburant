import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/affectation_model.dart';
import '../models/bon_carburant_model.dart';
import '../models/conducteur_model.dart';
import '../models/station_model.dart';
import '../models/user_model.dart';
import '../models/vehicule_model.dart';

/// Utilitaire central d'accès à la base locale SQLite (source de vérité hors ligne).
class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _database;

  static const String _dbName = 'fleet_fuel_uidt.db';
  static const int _dbVersion = 1;

  /// Hashage SHA-256 salé utilisé pour vérifier les mots de passe en mode hors ligne.
  static String hashPassword(String password, String email) {
    final normalizedEmail = email.trim().toLowerCase();
    final bytes = utf8.encode('uidt_fleet_2026:$normalizedEmail:$password');
    return sha256.convert(bytes).toString();
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    return openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nom TEXT NOT NULL,
        prenom TEXT NOT NULL,
        adresse TEXT DEFAULT '',
        telephone TEXT DEFAULT '',
        email TEXT NOT NULL UNIQUE COLLATE NOCASE,
        password_hash TEXT,
        role TEXT NOT NULL,
        uid_distant TEXT,
        conducteur_id INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE stations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nom TEXT NOT NULL,
        ville TEXT NOT NULL,
        adresse TEXT NOT NULL,
        carburants TEXT NOT NULL DEFAULT 'Gasoil, Super',
        contact TEXT DEFAULT '',
        actif INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE conducteurs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nom TEXT NOT NULL,
        prenom TEXT NOT NULL,
        telephone TEXT NOT NULL,
        email TEXT DEFAULT '',
        numero_permis TEXT DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE vehicules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        immatriculation TEXT NOT NULL UNIQUE COLLATE NOCASE,
        marque_modele TEXT NOT NULL,
        type TEXT NOT NULL,
        carburant TEXT NOT NULL,
        capacite_reservoir REAL NOT NULL,
        kilometrage INTEGER NOT NULL DEFAULT 0,
        etat TEXT NOT NULL DEFAULT 'actif',
        conducteur_id INTEGER,
        FOREIGN KEY (conducteur_id) REFERENCES conducteurs(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE affectations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vehicule_id INTEGER NOT NULL,
        conducteur_id INTEGER NOT NULL,
        date_debut TEXT NOT NULL,
        date_fin TEXT,
        notes TEXT DEFAULT '',
        FOREIGN KEY (vehicule_id) REFERENCES vehicules(id) ON DELETE CASCADE,
        FOREIGN KEY (conducteur_id) REFERENCES conducteurs(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE bons_carburant (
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
        statut TEXT NOT NULL DEFAULT 'en_attente',
        motif_rejet TEXT DEFAULT '',
        chemin_image TEXT DEFAULT '',
        statut_sync TEXT NOT NULL DEFAULT 'local',
        FOREIGN KEY (vehicule_id) REFERENCES vehicules(id) ON DELETE RESTRICT,
        FOREIGN KEY (conducteur_id) REFERENCES conducteurs(id) ON DELETE RESTRICT,
        FOREIGN KEY (station_id) REFERENCES stations(id) ON DELETE RESTRICT
      )
    ''');

    await _seedInitialData(db);
  }

  /// Pré-chargement automatique des stations imposées et des données de démonstration.
  Future<void> _seedInitialData(Database db) async {
    final stations = [
      const StationModel(
        nom: 'Station Oasis Thiès',
        ville: 'Thiès',
        adresse: 'Route de Dakar',
        carburants: 'Gasoil, Super',
        contact: '33 951 00 00',
      ),
      const StationModel(
        nom: 'Station Horizon Mbour',
        ville: 'Mbour',
        adresse: 'Avenue Caroline Faye',
        carburants: 'Gasoil, Super',
        contact: '33 957 11 22',
      ),
      const StationModel(
        nom: 'Station Teranga Rufisque',
        ville: 'Rufisque',
        adresse: 'Route de Bargny',
        carburants: 'Gasoil, Super',
        contact: '33 836 44 55',
      ),
      const StationModel(
        nom: 'Station Sahel Diamniadio',
        ville: 'Diamniadio',
        adresse: 'Sortie Pôle urbain',
        carburants: 'Gasoil, Super',
        contact: '33 890 12 34',
      ),
      const StationModel(
        nom: 'Station Baobab Kaolack',
        ville: 'Kaolack',
        adresse: 'Route de Kaolack Centre',
        carburants: 'Gasoil, Super',
        contact: '33 941 55 66',
      ),
    ];
    for (final s in stations) {
      await db.insert('stations', s.toMap());
    }

    // Conducteurs correspondant aux 3 tickets d'examen
    await db.insert('conducteurs', {
      'nom': 'Sow',
      'prenom': 'Ibrahima',
      'telephone': '77 100 10 01',
      'email': 'ibrahima.sow@flotte.sn',
      'numero_permis': 'SN-TH-2019-00142',
    });
    await db.insert('conducteurs', {
      'nom': 'Fall',
      'prenom': 'Moussa',
      'telephone': '77 100 10 02',
      'email': 'moussa.fall@flotte.sn',
      'numero_permis': 'SN-DK-2018-00257',
    });
    await db.insert('conducteurs', {
      'nom': 'Diallo',
      'prenom': 'Awa',
      'telephone': '77 100 10 03',
      'email': 'awa.diallo@flotte.sn',
      'numero_permis': 'SN-DK-2021-00363',
    });

    // Véhicules correspondant aux 3 tickets (kilométrages antérieurs aux tickets)
    await db.insert('vehicules', {
      'immatriculation': 'DK-4521-AB',
      'marque_modele': 'Camion Actros',
      'type': 'camion',
      'carburant': 'Gasoil',
      'capacite_reservoir': 400.0,
      'kilometrage': 184000,
      'etat': 'actif',
      'conducteur_id': 1,
    });
    await db.insert('vehicules', {
      'immatriculation': 'DK-7712-EF',
      'marque_modele': 'Camion Renault',
      'type': 'camion',
      'carburant': 'Gasoil',
      'capacite_reservoir': 350.0,
      'kilometrage': 251200,
      'etat': 'actif',
      'conducteur_id': 2,
    });
    await db.insert('vehicules', {
      'immatriculation': 'DK-8830-CD',
      'marque_modele': 'Toyota Hilux',
      'type': 'camionnette',
      'carburant': 'Super sans plomb',
      'capacite_reservoir': 80.0,
      'kilometrage': 96350,
      'etat': 'actif',
      'conducteur_id': 3,
    });
    await db.insert('vehicules', {
      'immatriculation': 'DK-1122-GH',
      'marque_modele': 'Peugeot 3008',
      'type': 'voiture',
      'carburant': 'Gasoil',
      'capacite_reservoir': 53.0,
      'kilometrage': 42800,
      'etat': 'maintenance',
      'conducteur_id': null,
    });

    await db.insert('affectations', {
      'vehicule_id': 1,
      'conducteur_id': 1,
      'date_debut': '2026-09-01',
      'date_fin': null,
      'notes': 'Affectation principale trajet Thiès - Dakar',
    });
    await db.insert('affectations', {
      'vehicule_id': 2,
      'conducteur_id': 2,
      'date_debut': '2026-09-15',
      'date_fin': null,
      'notes': 'Affectation logistique Mbour - Kaolack',
    });
    await db.insert('affectations', {
      'vehicule_id': 3,
      'conducteur_id': 3,
      'date_debut': '2026-10-01',
      'date_fin': null,
      'notes': 'Affectation missions terrain Rufisque',
    });

    // Comptes de démonstration (mots de passe stockés uniquement sous forme de hash salé)
    await db.insert('users', {
      'nom': 'Ndiaye',
      'prenom': 'Amadou',
      'adresse': 'Quartier Escale, Thiès',
      'telephone': '77 200 00 01',
      'email': 'gestionnaire@flotte.sn',
      'password_hash': hashPassword('Fleet2026!', 'gestionnaire@flotte.sn'),
      'role': 'gestionnaire',
      'uid_distant': '1',
      'conducteur_id': null,
    });
    await db.insert('users', {
      'nom': 'Sow',
      'prenom': 'Ibrahima',
      'adresse': 'Médina Fall, Thiès',
      'telephone': '77 100 10 01',
      'email': 'ibrahima.sow@flotte.sn',
      'password_hash': hashPassword('Driver2026!', 'ibrahima.sow@flotte.sn'),
      'role': 'conducteur',
      'uid_distant': '2',
      'conducteur_id': 1,
    });
    await db.insert('users', {
      'nom': 'Diop',
      'prenom': 'Fatou',
      'adresse': 'Cité Lamy, Thiès',
      'telephone': '77 200 00 99',
      'email': 'admin@flotte.sn',
      'password_hash': hashPassword('Admin2026!', 'admin@flotte.sn'),
      'role': 'administrateur',
      'uid_distant': '3',
      'conducteur_id': null,
    });
    await db.insert('users', {
      'nom': 'Sarr',
      'prenom': 'Ousmane',
      'adresse': 'Route de Dakar, Thiès',
      'telephone': '77 300 00 10',
      'email': 'agent@flotte.sn',
      'password_hash': hashPassword('Agent2026!', 'agent@flotte.sn'),
      'role': 'agent_station',
      'uid_distant': '4',
      'conducteur_id': null,
    });

    // Bons historiques (hors tickets d'examen BC-2026-0142/0157/0163)
    final historical = [
      {
        'numero_bon': 'BC-2026-0110',
        'date_heure': '2026-11-18T09:10:00',
        'vehicule_id': 1,
        'conducteur_id': 1,
        'station_id': 1,
        'type_carburant': 'Gasoil',
        'litres': 95.0,
        'prix_unitaire': 755.0,
        'montant': 71725.0,
        'kilometrage': 183650,
        'statut': 'valide',
        'motif_rejet': '',
        'chemin_image': '',
        'statut_sync': 'synchronise',
      },
      {
        'numero_bon': 'BC-2026-0118',
        'date_heure': '2026-12-02T11:30:00',
        'vehicule_id': 1,
        'conducteur_id': 1,
        'station_id': 4,
        'type_carburant': 'Gasoil',
        'litres': 110.0,
        'prix_unitaire': 755.0,
        'montant': 83050.0,
        'kilometrage': 184000,
        'statut': 'valide',
        'motif_rejet': '',
        'chemin_image': '',
        'statut_sync': 'synchronise',
      },
      {
        'numero_bon': 'BC-2026-0122',
        'date_heure': '2026-11-22T15:05:00',
        'vehicule_id': 2,
        'conducteur_id': 2,
        'station_id': 2,
        'type_carburant': 'Gasoil',
        'litres': 105.0,
        'prix_unitaire': 755.0,
        'montant': 79275.0,
        'kilometrage': 250850,
        'statut': 'valide',
        'motif_rejet': '',
        'chemin_image': '',
        'statut_sync': 'synchronise',
      },
      {
        'numero_bon': 'BC-2026-0125',
        'date_heure': '2026-12-05T16:40:00',
        'vehicule_id': 2,
        'conducteur_id': 2,
        'station_id': 5,
        'type_carburant': 'Gasoil',
        'litres': 98.0,
        'prix_unitaire': 755.0,
        'montant': 73990.0,
        'kilometrage': 251200,
        'statut': 'en_attente',
        'motif_rejet': '',
        'chemin_image': '',
        'statut_sync': 'local',
      },
      {
        'numero_bon': 'BC-2026-0129',
        'date_heure': '2026-11-28T08:20:00',
        'vehicule_id': 3,
        'conducteur_id': 3,
        'station_id': 3,
        'type_carburant': 'Super sans plomb',
        'litres': 38.0,
        'prix_unitaire': 990.0,
        'montant': 37620.0,
        'kilometrage': 95950,
        'statut': 'valide',
        'motif_rejet': '',
        'chemin_image': '',
        'statut_sync': 'synchronise',
      },
      {
        'numero_bon': 'BC-2026-0133',
        'date_heure': '2026-12-08T17:15:00',
        'vehicule_id': 3,
        'conducteur_id': 3,
        'station_id': 3,
        'type_carburant': 'Super sans plomb',
        'litres': 40.0,
        'prix_unitaire': 990.0,
        'montant': 39600.0,
        'kilometrage': 96350,
        'statut': 'rejete',
        'motif_rejet': 'Ticket flou - photo illisible à renouveler',
        'chemin_image': '',
        'statut_sync': 'synchronise',
      },
    ];
    for (final b in historical) {
      await db.insert('bons_carburant', b);
    }
  }

  // ==================== USERS ====================

  Future<UserModel?> getUserByEmail(String email) async {
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'LOWER(email) = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
  }

  Future<UserModel> upsertUser(UserModel user) async {
    final db = await database;
    final existing = await getUserByEmail(user.email);
    if (existing != null) {
      final merged = user.copyWith(
        id: existing.id,
        passwordHash: user.passwordHash ?? existing.passwordHash,
        conducteurId: user.conducteurId ?? existing.conducteurId,
      );
      await db.update(
        'users',
        merged.toMap(),
        where: 'id = ?',
        whereArgs: [existing.id],
      );
      return merged;
    } else {
      final id = await db.insert('users', user.toMap());
      return user.copyWith(id: id);
    }
  }

  // ==================== STATIONS ====================

  Future<List<StationModel>> getStations({bool includeInactive = true}) async {
    final db = await database;
    final rows = await db.query(
      'stations',
      where: includeInactive ? null : 'actif = 1',
      orderBy: 'nom ASC',
    );
    return rows.map(StationModel.fromMap).toList();
  }

  Future<int> insertStation(StationModel station) async {
    final db = await database;
    return db.insert('stations', station.toMap());
  }

  Future<int> updateStation(StationModel station) async {
    final db = await database;
    return db.update(
      'stations',
      station.toMap(),
      where: 'id = ?',
      whereArgs: [station.id],
    );
  }

  // ==================== CONDUCTEURS ====================

  Future<List<ConducteurModel>> getConducteurs({String query = ''}) async {
    final db = await database;
    final trimmed = query.trim();
    final rows = trimmed.isEmpty
        ? await db.query('conducteurs', orderBy: 'nom ASC, prenom ASC')
        : await db.query(
            'conducteurs',
            where:
                'nom LIKE ? OR prenom LIKE ? OR telephone LIKE ? OR email LIKE ? OR numero_permis LIKE ?',
            whereArgs: List.filled(5, '%$trimmed%'),
            orderBy: 'nom ASC, prenom ASC',
          );
    return rows.map(ConducteurModel.fromMap).toList();
  }

  Future<int> insertConducteur(ConducteurModel c) async {
    final db = await database;
    return db.insert('conducteurs', c.toMap());
  }

  Future<int> updateConducteur(ConducteurModel c) async {
    final db = await database;
    return db.update(
      'conducteurs',
      c.toMap(),
      where: 'id = ?',
      whereArgs: [c.id],
    );
  }

  Future<void> deleteConducteur(int id) async {
    final db = await database;
    final refs = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM bons_carburant WHERE conducteur_id = ?',
            [id],
          ),
        ) ??
        0;
    if (refs > 0) {
      throw Exception(
        'Ce conducteur est lié à $refs bon(s) de carburant et ne peut pas être supprimé.',
      );
    }
    await db.delete('conducteurs', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== VEHICULES & AFFECTATIONS ====================

  Future<List<VehiculeModel>> getVehicules({String query = ''}) async {
    final db = await database;
    final trimmed = query.trim();
    final sql = '''
      SELECT v.*, c.nom AS conducteur_nom, c.prenom AS conducteur_prenom
      FROM vehicules v
      LEFT JOIN conducteurs c ON c.id = v.conducteur_id
      ${trimmed.isEmpty ? '' : 'WHERE v.immatriculation LIKE ? OR v.marque_modele LIKE ? OR c.nom LIKE ? OR c.prenom LIKE ?'}
      ORDER BY v.immatriculation ASC
    ''';
    final rows = trimmed.isEmpty
        ? await db.rawQuery(sql)
        : await db.rawQuery(sql, List.filled(4, '%$trimmed%'));
    return rows.map(VehiculeModel.fromMap).toList();
  }

  Future<VehiculeModel?> getVehiculeById(int id) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT v.*, c.nom AS conducteur_nom, c.prenom AS conducteur_prenom
      FROM vehicules v
      LEFT JOIN conducteurs c ON c.id = v.conducteur_id
      WHERE v.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return VehiculeModel.fromMap(rows.first);
  }

  Future<int> insertVehicule(VehiculeModel v) async {
    final db = await database;
    final id = await db.insert('vehicules', v.toMap());
    if (v.conducteurId != null) {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      await db.insert('affectations', {
        'vehicule_id': id,
        'conducteur_id': v.conducteurId,
        'date_debut': today,
        'date_fin': null,
        'notes': 'Affectation initiale',
      });
    }
    return id;
  }

  Future<void> updateVehicule(VehiculeModel v) async {
    final db = await database;
    final existing = await getVehiculeById(v.id!);
    await db.update(
      'vehicules',
      v.toMap(),
      where: 'id = ?',
      whereArgs: [v.id],
    );

    if (existing != null && existing.conducteurId != v.conducteurId) {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      await db.update(
        'affectations',
        {'date_fin': today},
        where: 'vehicule_id = ? AND date_fin IS NULL',
        whereArgs: [v.id],
      );
      if (v.conducteurId != null) {
        await db.insert('affectations', {
          'vehicule_id': v.id,
          'conducteur_id': v.conducteurId,
          'date_debut': today,
          'date_fin': null,
          'notes': 'Changement d’affectation',
        });
      }
    }
  }

  Future<void> deleteVehicule(int id) async {
    final db = await database;
    final refs = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM bons_carburant WHERE vehicule_id = ?',
            [id],
          ),
        ) ??
        0;
    if (refs > 0) {
      throw Exception(
        'Ce véhicule est lié à $refs bon(s) de carburant et ne peut pas être supprimé.',
      );
    }
    await db.delete('vehicules', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<AffectationModel>> getAffectationsForVehicule(int vehiculeId) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT a.*, c.nom AS conducteur_nom, c.prenom AS conducteur_prenom, v.immatriculation AS vehicule_immatriculation
      FROM affectations a
      JOIN conducteurs c ON c.id = a.conducteur_id
      JOIN vehicules v ON v.id = a.vehicule_id
      WHERE a.vehicule_id = ?
      ORDER BY a.date_debut DESC, a.id DESC
      ''',
      [vehiculeId],
    );
    return rows.map(AffectationModel.fromMap).toList();
  }

  // ==================== BONS DE CARBURANT ====================

  Future<List<BonCarburantModel>> getBons({
    String query = '',
    String? statut,
    int? vehiculeId,
    int? conducteurId,
    int? stationId,
    String? dateDebut,
    String? dateFin,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object>[];

    if (statut != null && statut.isNotEmpty) {
      where.add('b.statut = ?');
      args.add(statut);
    }
    if (vehiculeId != null) {
      where.add('b.vehicule_id = ?');
      args.add(vehiculeId);
    }
    if (conducteurId != null) {
      where.add('b.conducteur_id = ?');
      args.add(conducteurId);
    }
    if (stationId != null) {
      where.add('b.station_id = ?');
      args.add(stationId);
    }
    if (dateDebut != null && dateDebut.isNotEmpty) {
      where.add('substr(b.date_heure, 1, 10) >= ?');
      args.add(dateDebut);
    }
    if (dateFin != null && dateFin.isNotEmpty) {
      where.add('substr(b.date_heure, 1, 10) <= ?');
      args.add(dateFin);
    }
    final trimmed = query.trim();
    if (trimmed.isNotEmpty) {
      where.add(
        '(b.numero_bon LIKE ? OR v.immatriculation LIKE ? OR c.nom LIKE ? OR c.prenom LIKE ? OR s.nom LIKE ?)',
      );
      args.addAll(List.filled(5, '%$trimmed%'));
    }

    final sql = '''
      SELECT b.*,
             v.immatriculation AS vehicule_immatriculation,
             v.marque_modele AS vehicule_marque_modele,
             c.nom AS conducteur_nom,
             c.prenom AS conducteur_prenom,
             c.email AS conducteur_email,
             s.nom AS station_nom,
             s.ville AS station_ville
      FROM bons_carburant b
      JOIN vehicules v ON v.id = b.vehicule_id
      JOIN conducteurs c ON c.id = b.conducteur_id
      JOIN stations s ON s.id = b.station_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY b.date_heure DESC, b.id DESC
    ''';

    final rows = await db.rawQuery(sql, args);
    return rows.map(BonCarburantModel.fromMap).toList();
  }

  Future<BonCarburantModel?> getBonById(int id) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT b.*,
             v.immatriculation AS vehicule_immatriculation,
             v.marque_modele AS vehicule_marque_modele,
             c.nom AS conducteur_nom,
             c.prenom AS conducteur_prenom,
             c.email AS conducteur_email,
             s.nom AS station_nom,
             s.ville AS station_ville
      FROM bons_carburant b
      JOIN vehicules v ON v.id = b.vehicule_id
      JOIN conducteurs c ON c.id = b.conducteur_id
      JOIN stations s ON s.id = b.station_id
      WHERE b.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return BonCarburantModel.fromMap(rows.first);
  }

  /// Vérifie les doublons par numéro de bon OU combinaison identique (véhicule + station + date/heure + litres + montant).
  Future<bool> bonExisteDeja(BonCarburantModel bon, {int? excludeId}) async {
    final db = await database;
    final numero = bon.numeroBon.trim().toUpperCase();
    final byNum = await db.query(
      'bons_carburant',
      columns: ['id'],
      where: excludeId == null
          ? 'UPPER(numero_bon) = ?'
          : 'UPPER(numero_bon) = ? AND id != ?',
      whereArgs: excludeId == null ? [numero] : [numero, excludeId],
      limit: 1,
    );
    if (byNum.isNotEmpty) return true;

    final dateKey = bon.dateHeure.length >= 16
        ? bon.dateHeure.substring(0, 16)
        : bon.dateHeure;
    final byData = await db.rawQuery(
      excludeId == null
          ? '''
            SELECT id FROM bons_carburant
            WHERE vehicule_id = ? AND station_id = ?
              AND substr(date_heure, 1, 16) = ?
              AND abs(litres - ?) < 0.01 AND abs(montant - ?) < 1
            LIMIT 1
            '''
          : '''
            SELECT id FROM bons_carburant
            WHERE vehicule_id = ? AND station_id = ?
              AND substr(date_heure, 1, 16) = ?
              AND abs(litres - ?) < 0.01 AND abs(montant - ?) < 1
              AND id != ?
            LIMIT 1
            ''',
      excludeId == null
          ? [bon.vehiculeId, bon.stationId, dateKey, bon.litres, bon.montant]
          : [
              bon.vehiculeId,
              bon.stationId,
              dateKey,
              bon.litres,
              bon.montant,
              excludeId,
            ],
    );
    return byData.isNotEmpty;
  }

  Future<int> insertBon(BonCarburantModel bon) async {
    final db = await database;
    final isDup = await bonExisteDeja(bon);
    if (isDup) {
      throw Exception(
        'Doublon détecté : le ticket ${bon.numeroBon.toUpperCase()} (ou des données identiques) est déjà enregistré.',
      );
    }

    final id = await db.insert('bons_carburant', bon.toMap());
    // Mettre à jour le kilométrage du véhicule si le nouveau est supérieur
    await db.rawUpdate(
      'UPDATE vehicules SET kilometrage = ? WHERE id = ? AND kilometrage < ?',
      [bon.kilometrage, bon.vehiculeId, bon.kilometrage],
    );
    return id;
  }

  Future<void> updateBon(BonCarburantModel bon) async {
    final db = await database;
    final isDup = await bonExisteDeja(bon, excludeId: bon.id);
    if (isDup) {
      throw Exception(
        'Doublon détecté : un autre bon possède déjà ce numéro ou ces données.',
      );
    }
    await db.update(
      'bons_carburant',
      bon.toMap(),
      where: 'id = ?',
      whereArgs: [bon.id],
    );
    await db.rawUpdate(
      'UPDATE vehicules SET kilometrage = ? WHERE id = ? AND kilometrage < ?',
      [bon.kilometrage, bon.vehiculeId, bon.kilometrage],
    );
  }

  Future<void> updateBonStatut(int id, String statut, {String motifRejet = ''}) async {
    final db = await database;
    await db.update(
      'bons_carburant',
      {
        'statut': statut,
        'motif_rejet': motifRejet,
        'statut_sync': 'local',
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteBon(int id) async {
    final db = await database;
    await db.delete('bons_carburant', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<BonCarburantModel>> getPendingSyncBons() async {
    final all = await getBons();
    return all.where((b) => b.statutSync != 'synchronise').toList();
  }

  Future<void> markBonSynced(String numeroBon, String status) async {
    final db = await database;
    await db.update(
      'bons_carburant',
      {'statut_sync': status},
      where: 'UPPER(numero_bon) = ?',
      whereArgs: [numeroBon.trim().toUpperCase()],
    );
  }

  Future<int> getUnsyncedCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM bons_carburant WHERE statut_sync != 'synchronise'",
          ),
        ) ??
        0;
  }
}
