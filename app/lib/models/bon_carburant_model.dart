/// Modèle représentant un bon de carburant issu d'un scan OCR ou d'une saisie manuelle.
class BonCarburantModel {
  const BonCarburantModel({
    this.id,
    required this.numeroBon,
    required this.dateHeure,
    required this.vehiculeId,
    required this.conducteurId,
    required this.stationId,
    required this.typeCarburant,
    required this.litres,
    required this.prixUnitaire,
    required this.montant,
    required this.kilometrage,
    this.statut = 'en_attente',
    this.motifRejet = '',
    this.cheminImage = '',
    this.statutSync = 'local',
    this.vehiculeImmatriculation,
    this.vehiculeMarqueModele,
    this.conducteurNomComplet,
    this.conducteurEmail,
    this.stationNom,
    this.stationVille,
  });

  final int? id;
  final String numeroBon;
  final String dateHeure; // ISO-8601 : YYYY-MM-DDTHH:mm:ss
  final int vehiculeId;
  final int conducteurId;
  final int stationId;
  final String typeCarburant;
  final double litres;
  final double prixUnitaire;
  final double montant;
  final int kilometrage;
  final String statut; // cree | en_attente | valide | rejete
  final String motifRejet;
  final String cheminImage;
  final String statutSync; // local | synchronise | erreur

  // Champs joints pour affichage riche
  final String? vehiculeImmatriculation;
  final String? vehiculeMarqueModele;
  final String? conducteurNomComplet;
  final String? conducteurEmail;
  final String? stationNom;
  final String? stationVille;

  String get statutLabel {
    switch (statut) {
      case 'cree':
        return 'Créé';
      case 'en_attente':
        return 'En attente';
      case 'valide':
        return 'Validé';
      case 'rejete':
        return 'Rejeté';
      default:
        return statut;
    }
  }

  String get syncLabel {
    switch (statutSync) {
      case 'synchronise':
        return 'Synchronisé';
      case 'erreur':
        return 'Erreur sync';
      default:
        return 'En attente sync';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'numero_bon': numeroBon.trim().toUpperCase(),
      'date_heure': dateHeure,
      'vehicule_id': vehiculeId,
      'conducteur_id': conducteurId,
      'station_id': stationId,
      'type_carburant': typeCarburant.trim(),
      'litres': litres,
      'prix_unitaire': prixUnitaire,
      'montant': montant,
      'kilometrage': kilometrage,
      'statut': statut,
      'motif_rejet': motifRejet,
      'chemin_image': cheminImage,
      'statut_sync': statutSync,
    };
  }

  Map<String, dynamic> toSyncJson() {
    return {
      'numero_bon': numeroBon.trim().toUpperCase(),
      'date_heure': dateHeure,
      'vehicule_id': vehiculeId,
      'immatriculation': vehiculeImmatriculation,
      'conducteur_id': conducteurId,
      'conducteur_email': conducteurEmail,
      'station_id': stationId,
      'station_nom': stationNom,
      'type_carburant': typeCarburant,
      'litres': litres,
      'prix_unitaire': prixUnitaire,
      'montant': montant,
      'kilometrage': kilometrage,
      'statut': statut,
      'motif_rejet': motifRejet,
      'nom_image': cheminImage.isEmpty
          ? ''
          : cheminImage.split(RegExp(r'[\\/]')).last,
    };
  }

  factory BonCarburantModel.fromMap(Map<String, dynamic> map) {
    final cNom = (map['conducteur_nom'] ?? '').toString();
    final cPrenom = (map['conducteur_prenom'] ?? '').toString();
    final cJoined = '$cPrenom $cNom'.trim();

    return BonCarburantModel(
      id: map['id'] as int?,
      numeroBon: (map['numero_bon'] ?? '').toString(),
      dateHeure: (map['date_heure'] ?? '').toString(),
      vehiculeId: (map['vehicule_id'] as num).toInt(),
      conducteurId: (map['conducteur_id'] as num).toInt(),
      stationId: (map['station_id'] as num).toInt(),
      typeCarburant: (map['type_carburant'] ?? 'Gasoil').toString(),
      litres: (map['litres'] as num?)?.toDouble() ?? 0,
      prixUnitaire: (map['prix_unitaire'] as num?)?.toDouble() ?? 0,
      montant: (map['montant'] as num?)?.toDouble() ?? 0,
      kilometrage: (map['kilometrage'] as num?)?.toInt() ?? 0,
      statut: (map['statut'] ?? 'en_attente').toString(),
      motifRejet: (map['motif_rejet'] ?? '').toString(),
      cheminImage: (map['chemin_image'] ?? '').toString(),
      statutSync: (map['statut_sync'] ?? 'local').toString(),
      vehiculeImmatriculation: map['vehicule_immatriculation']?.toString(),
      vehiculeMarqueModele: map['vehicule_marque_modele']?.toString(),
      conducteurNomComplet: cJoined.isEmpty ? null : cJoined,
      conducteurEmail: map['conducteur_email']?.toString(),
      stationNom: map['station_nom']?.toString(),
      stationVille: map['station_ville']?.toString(),
    );
  }

  BonCarburantModel copyWith({
    int? id,
    String? numeroBon,
    String? dateHeure,
    int? vehiculeId,
    int? conducteurId,
    int? stationId,
    String? typeCarburant,
    double? litres,
    double? prixUnitaire,
    double? montant,
    int? kilometrage,
    String? statut,
    String? motifRejet,
    String? cheminImage,
    String? statutSync,
  }) {
    return BonCarburantModel(
      id: id ?? this.id,
      numeroBon: numeroBon ?? this.numeroBon,
      dateHeure: dateHeure ?? this.dateHeure,
      vehiculeId: vehiculeId ?? this.vehiculeId,
      conducteurId: conducteurId ?? this.conducteurId,
      stationId: stationId ?? this.stationId,
      typeCarburant: typeCarburant ?? this.typeCarburant,
      litres: litres ?? this.litres,
      prixUnitaire: prixUnitaire ?? this.prixUnitaire,
      montant: montant ?? this.montant,
      kilometrage: kilometrage ?? this.kilometrage,
      statut: statut ?? this.statut,
      motifRejet: motifRejet ?? this.motifRejet,
      cheminImage: cheminImage ?? this.cheminImage,
      statutSync: statutSync ?? this.statutSync,
      vehiculeImmatriculation: vehiculeImmatriculation,
      vehiculeMarqueModele: vehiculeMarqueModele,
      conducteurNomComplet: conducteurNomComplet,
      conducteurEmail: conducteurEmail,
      stationNom: stationNom,
      stationVille: stationVille,
    );
  }
}
