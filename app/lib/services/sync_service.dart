import 'package:connectivity_plus/connectivity_plus.dart';

import '../database/database_helper.dart';
import '../models/station_model.dart';
import 'api_service.dart';

/// Rapport détaillé retourné après une tentative de synchronisation.
class SyncReport {
  const SyncReport({
    required this.success,
    required this.message,
    this.pushedCount = 0,
    this.skippedCount = 0,
    this.errorCount = 0,
    this.stationsSynced = 0,
  });

  final bool success;
  final String message;
  final int pushedCount;
  final int skippedCount;
  final int errorCount;
  final int stationsSynced;
}

/// Service de synchronisation bidirectionnelle hors-ligne <-> API REST distante.
class SyncService {
  SyncService._();

  static final SyncService instance = SyncService._();

  Future<bool> hasNetworkConnection() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Pousse les bons saisis localement vers l'API REST puis récupère les stations/statuts à jour.
  Future<SyncReport> synchronize() async {
    final connected = await hasNetworkConnection();
    if (!connected) {
      return const SyncReport(
        success: false,
        message: 'Aucune connexion réseau détectée. Vos données restent sauvegardées dans SQLite.',
      );
    }

    if (ApiService.instance.token == null || ApiService.instance.token!.isEmpty) {
      return const SyncReport(
        success: false,
        message: 'Session hors ligne : reconnectez-vous avec l’API REST active pour obtenir un jeton JWT.',
      );
    }

    try {
      final pendingBons = await DatabaseHelper.instance.getPendingSyncBons();
      int pushed = 0;
      int skipped = 0;
      int errors = 0;

      if (pendingBons.isNotEmpty) {
        final pushRes = await ApiService.instance.post(
          '/sync/push',
          {'bons': pendingBons.map((b) => b.toSyncJson()).toList()},
        ) as Map<String, dynamic>;

        final syncedList = (pushRes['synced'] as List<dynamic>? ?? []);
        final skippedList = (pushRes['skipped'] as List<dynamic>? ?? []);
        final errorList = (pushRes['errors'] as List<dynamic>? ?? []);

        for (final item in syncedList) {
          final numBon = (item as Map<String, dynamic>)['numero_bon'].toString();
          await DatabaseHelper.instance.markBonSynced(numBon, 'synchronise');
          pushed++;
        }
        for (final item in skippedList) {
          final numBon = (item as Map<String, dynamic>)['numero_bon'].toString();
          await DatabaseHelper.instance.markBonSynced(numBon, 'synchronise');
          skipped++;
        }
        for (final item in errorList) {
          final numBon = (item as Map<String, dynamic>)['numero_bon'].toString();
          await DatabaseHelper.instance.markBonSynced(numBon, 'erreur');
          errors++;
        }
      }

      // Pull léger : mise à jour des stations distantes et statuts des bons existants
      final pullRes = await ApiService.instance.get('/sync/pull') as Map<String, dynamic>;
      int stationsSynced = 0;
      final remoteStations = pullRes['stations'] as List<dynamic>? ?? [];
      final localStations = await DatabaseHelper.instance.getStations();
      final localStationNames =
          localStations.map((s) => s.nom.toLowerCase()).toSet();

      for (final raw in remoteStations) {
        final map = raw as Map<String, dynamic>;
        final nom = (map['nom'] ?? '').toString();
        if (nom.isNotEmpty && !localStationNames.contains(nom.toLowerCase())) {
          await DatabaseHelper.instance.insertStation(
            StationModel(
              nom: nom,
              ville: (map['ville'] ?? '').toString(),
              adresse: (map['adresse'] ?? '').toString(),
              carburants: (map['carburants'] ?? 'Gasoil, Super').toString(),
              contact: (map['contact'] ?? '').toString(),
              actif: map['actif'] == 1,
            ),
          );
          stationsSynced++;
        }
      }

      final remoteBons = pullRes['bons'] as List<dynamic>? ?? [];
      for (final raw in remoteBons) {
        final map = raw as Map<String, dynamic>;
        final numero = (map['numero_bon'] ?? '').toString().toUpperCase();
        final remoteStatut = (map['statut'] ?? '').toString();
        if (numero.isNotEmpty && remoteStatut.isNotEmpty) {
          final db = await DatabaseHelper.instance.database;
          await db.rawUpdate(
            "UPDATE bons_carburant SET statut = ?, motif_rejet = ?, statut_sync = 'synchronise' WHERE UPPER(numero_bon) = ?",
            [remoteStatut, (map['motif_rejet'] ?? '').toString(), numero],
          );
        }
      }

      final msg =
          'Sync réussie : $pushed envoyé(s), $skipped déjà présent(s), $errors erreur(s), $stationsSynced nouvelle(s) station(s).';
      return SyncReport(
        success: errors == 0,
        message: msg,
        pushedCount: pushed,
        skippedCount: skipped,
        errorCount: errors,
        stationsSynced: stationsSynced,
      );
    } on ApiException catch (e) {
      return SyncReport(success: false, message: e.message);
    }
  }
}
