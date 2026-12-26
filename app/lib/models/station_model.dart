/// Modèle représentant une station-service partenaire.
class StationModel {
  const StationModel({
    this.id,
    required this.nom,
    required this.ville,
    required this.adresse,
    this.carburants = 'Gasoil, Super',
    this.contact = '',
    this.actif = true,
  });

  final int? id;
  final String nom;
  final String ville;
  final String adresse;
  final String carburants;
  final String contact;
  final bool actif;

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nom': nom.trim(),
      'ville': ville.trim(),
      'adresse': adresse.trim(),
      'carburants': carburants.trim(),
      'contact': contact.trim(),
      'actif': actif ? 1 : 0,
    };
  }

  factory StationModel.fromMap(Map<String, dynamic> map) {
    final actifVal = map['actif'];
    return StationModel(
      id: map['id'] as int?,
      nom: (map['nom'] ?? '').toString(),
      ville: (map['ville'] ?? '').toString(),
      adresse: (map['adresse'] ?? '').toString(),
      carburants: (map['carburants'] ?? 'Gasoil, Super').toString(),
      contact: (map['contact'] ?? '').toString(),
      actif: actifVal == 1 || actifVal == true,
    );
  }

  StationModel copyWith({
    int? id,
    String? nom,
    String? ville,
    String? adresse,
    String? carburants,
    String? contact,
    bool? actif,
  }) {
    return StationModel(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      ville: ville ?? this.ville,
      adresse: adresse ?? this.adresse,
      carburants: carburants ?? this.carburants,
      contact: contact ?? this.contact,
      actif: actif ?? this.actif,
    );
  }
}
