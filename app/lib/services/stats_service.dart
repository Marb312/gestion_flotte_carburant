import '../database/database_helper.dart';
import '../models/bon_carburant_model.dart';

/// Consommation moyenne calculée pour un véhicule.
class VehicleConsumption {
  const VehicleConsumption({
    required this.immatriculation,
    required this.marqueModele,
    required this.litresTotal,
    required this.distanceKm,
    required this.litresPar100Km,
  });

  final String immatriculation;
  final String marqueModele;
  final double litresTotal;
  final int distanceKm;
  final double? litresPar100Km;
}

/// Snapshot consolidé affiché sur le tableau de bord.
class DashboardStats {
  const DashboardStats({
    required this.totalVehicules,
    required this.vehiculesActifs,
    required this.totalConducteurs,
    required this.bonsCrees,
    required this.bonsEnAttente,
    required this.bonsValides,
    required this.bonsRejetes,
    required this.totalLitres,
    required this.depensesMoisFcfa,
    required this.depensesTotalesFcfa,
    required this.unsyncedCount,
    required this.consommations,
    required this.depensesParStation,
    required this.depensesParCarburant,
    required this.depensesParMois,
  });

  final int totalVehicules;
  final int vehiculesActifs;
  final int totalConducteurs;
  final int bonsCrees;
  final int bonsEnAttente;
  final int bonsValides;
  final int bonsRejetes;
  final double totalLitres;
  final double depensesMoisFcfa;
  final double depensesTotalesFcfa;
  final int unsyncedCount;
  final List<VehicleConsumption> consommations;
  final Map<String, double> depensesParStation;
  final Map<String, double> depensesParCarburant;
  final Map<String, double> depensesParMois;
}

class StatsService {
  const StatsService._();

  static Future<DashboardStats> compute({int? onlyConducteurId}) async {
    final db = DatabaseHelper.instance;
    final vehicules = await db.getVehicules();
    final conducteurs = await db.getConducteurs();
    final bons = await db.getBons(conducteurId: onlyConducteurId);
    final unsynced = await db.getUnsyncedCount();

    int crees = 0;
    int enAttente = 0;
    int valides = 0;
    int rejetes = 0;
    double totalLitres = 0;
    double depensesTotales = 0;
    double depensesMois = 0;

    final now = DateTime.now();
    final currentMonthPrefix =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';

    final parStation = <String, double>{};
    final parCarburant = <String, double>{};
    final parMois = <String, double>{};
    final bonsParVehicule = <int, List<BonCarburantModel>>{};

    for (final b in bons) {
      switch (b.statut) {
        case 'cree':
          crees++;
          break;
        case 'en_attente':
          enAttente++;
          break;
        case 'valide':
          valides++;
          break;
        case 'rejete':
          rejetes++;
          break;
      }

      if (b.statut != 'rejete') {
        totalLitres += b.litres;
        depensesTotales += b.montant;

        if (b.dateHeure.startsWith(currentMonthPrefix)) {
          depensesMois += b.montant;
        }

        final stationKey = (b.stationVille ?? b.stationNom ?? 'Autre');
        parStation[stationKey] = (parStation[stationKey] ?? 0) + b.montant;

        parCarburant[b.typeCarburant] =
            (parCarburant[b.typeCarburant] ?? 0) + b.montant;

        final monthKey =
            b.dateHeure.length >= 7 ? b.dateHeure.substring(0, 7) : 'N/A';
        parMois[monthKey] = (parMois[monthKey] ?? 0) + b.montant;

        bonsParVehicule.putIfAbsent(b.vehiculeId, () => []).add(b);
      }
    }

    // Fallback utile si aucun plein n'est enregistré sur le mois système exact
    if (depensesMois == 0 && parMois.isNotEmpty) {
      final sortedMonths = parMois.keys.toList()..sort();
      depensesMois = parMois[sortedMonths.last] ?? 0;
    }

    final consommations = <VehicleConsumption>[];
    for (final v in vehicules) {
      final vBons = bonsParVehicule[v.id] ?? [];
      if (vBons.isEmpty) continue;
      vBons.sort((a, b) => a.kilometrage.compareTo(b.kilometrage));
      final totalL = vBons.fold<double>(0, (sum, e) => sum + e.litres);
      int distance = 0;
      double? avg;
      if (vBons.length >= 2) {
        distance = vBons.last.kilometrage - vBons.first.kilometrage;
        // Pour la conso L/100km on somme les litres ajoutés après le premier plein de référence
        final litresConsommes =
            vBons.skip(1).fold<double>(0, (sum, e) => sum + e.litres);
        if (distance > 0) {
          avg = (litresConsommes / distance) * 100;
        }
      }
      consommations.add(
        VehicleConsumption(
          immatriculation: v.immatriculation,
          marqueModele: v.marqueModele,
          litresTotal: totalL,
          distanceKm: distance,
          litresPar100Km: avg,
        ),
      );
    }

    final sortedParMois = Map.fromEntries(
      parMois.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );

    return DashboardStats(
      totalVehicules: vehicules.length,
      vehiculesActifs: vehicules.where((v) => v.etat == 'actif').length,
      totalConducteurs: conducteurs.length,
      bonsCrees: crees,
      bonsEnAttente: enAttente,
      bonsValides: valides,
      bonsRejetes: rejetes,
      totalLitres: totalLitres,
      depensesMoisFcfa: depensesMois,
      depensesTotalesFcfa: depensesTotales,
      unsyncedCount: unsynced,
      consommations: consommations,
      depensesParStation: parStation,
      depensesParCarburant: parCarburant,
      depensesParMois: sortedParMois,
    );
  }
}
