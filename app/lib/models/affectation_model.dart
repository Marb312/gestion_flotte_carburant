/// Historique des affectations d'un conducteur à un véhicule.
class AffectationModel {
  const AffectationModel({
    this.id,
    required this.vehiculeId,
    required this.conducteurId,
    required this.dateDebut,
    this.dateFin,
    this.notes = '',
    this.conducteurNomComplet,
    this.vehiculeImmatriculation,
  });

  final int? id;
  final int vehiculeId;
  final int conducteurId;
  final String dateDebut;
  final String? dateFin;
  final String notes;
  final String? conducteurNomComplet;
  final String? vehiculeImmatriculation;

  bool get estActive => dateFin == null || dateFin!.isEmpty;

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'vehicule_id': vehiculeId,
      'conducteur_id': conducteurId,
      'date_debut': dateDebut,
      'date_fin': dateFin,
      'notes': notes,
    };
  }

  factory AffectationModel.fromMap(Map<String, dynamic> map) {
    final nom = (map['conducteur_nom'] ?? '').toString();
    final prenom = (map['conducteur_prenom'] ?? '').toString();
    final joined = '$prenom $nom'.trim();
    return AffectationModel(
      id: map['id'] as int?,
      vehiculeId: (map['vehicule_id'] as num).toInt(),
      conducteurId: (map['conducteur_id'] as num).toInt(),
      dateDebut: (map['date_debut'] ?? '').toString(),
      dateFin: map['date_fin']?.toString(),
      notes: (map['notes'] ?? '').toString(),
      conducteurNomComplet: joined.isEmpty ? null : joined,
      vehiculeImmatriculation: map['vehicule_immatriculation']?.toString(),
    );
  }
}
