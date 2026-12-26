/// Modèle représentant un véhicule de la flotte.
class VehiculeModel {
  const VehiculeModel({
    this.id,
    required this.immatriculation,
    required this.marqueModele,
    required this.type,
    required this.carburant,
    required this.capaciteReservoir,
    this.kilometrage = 0,
    this.etat = 'actif',
    this.conducteurId,
    this.conducteurNomComplet,
  });

  final int? id;
  final String immatriculation;
  final String marqueModele;
  final String type; // voiture | camionnette | camion
  final String carburant; // Gasoil | Super sans plomb | Autre
  final double capaciteReservoir;
  final int kilometrage;
  final String etat; // actif | immobilise | maintenance
  final int? conducteurId;
  final String? conducteurNomComplet;

  String get typeLabel {
    switch (type) {
      case 'voiture':
        return 'Voiture';
      case 'camionnette':
        return 'Camionnette';
      case 'camion':
        return 'Camion';
      default:
        return type;
    }
  }

  String get etatLabel {
    switch (etat) {
      case 'actif':
        return 'Actif';
      case 'immobilise':
        return 'Immobilisé';
      case 'maintenance':
        return 'En maintenance';
      default:
        return etat;
    }
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'immatriculation': immatriculation.trim().toUpperCase(),
      'marque_modele': marqueModele.trim(),
      'type': type,
      'carburant': carburant.trim(),
      'capacite_reservoir': capaciteReservoir,
      'kilometrage': kilometrage,
      'etat': etat,
      'conducteur_id': conducteurId,
    };
  }

  factory VehiculeModel.fromMap(Map<String, dynamic> map) {
    final nom = (map['conducteur_nom'] ?? '').toString();
    final prenom = (map['conducteur_prenom'] ?? '').toString();
    final joined = '$prenom $nom'.trim();
    return VehiculeModel(
      id: map['id'] as int?,
      immatriculation: (map['immatriculation'] ?? '').toString(),
      marqueModele: (map['marque_modele'] ?? '').toString(),
      type: (map['type'] ?? 'voiture').toString(),
      carburant: (map['carburant'] ?? 'Gasoil').toString(),
      capaciteReservoir: (map['capacite_reservoir'] as num?)?.toDouble() ?? 60,
      kilometrage: (map['kilometrage'] as num?)?.toInt() ?? 0,
      etat: (map['etat'] ?? 'actif').toString(),
      conducteurId: map['conducteur_id'] as int?,
      conducteurNomComplet: joined.isEmpty ? null : joined,
    );
  }

  VehiculeModel copyWith({
    int? id,
    String? immatriculation,
    String? marqueModele,
    String? type,
    String? carburant,
    double? capaciteReservoir,
    int? kilometrage,
    String? etat,
    int? conducteurId,
    String? conducteurNomComplet,
  }) {
    return VehiculeModel(
      id: id ?? this.id,
      immatriculation: immatriculation ?? this.immatriculation,
      marqueModele: marqueModele ?? this.marqueModele,
      type: type ?? this.type,
      carburant: carburant ?? this.carburant,
      capaciteReservoir: capaciteReservoir ?? this.capaciteReservoir,
      kilometrage: kilometrage ?? this.kilometrage,
      etat: etat ?? this.etat,
      conducteurId: conducteurId ?? this.conducteurId,
      conducteurNomComplet: conducteurNomComplet ?? this.conducteurNomComplet,
    );
  }
}
