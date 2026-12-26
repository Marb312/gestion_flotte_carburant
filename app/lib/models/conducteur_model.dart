/// Modèle représentant un conducteur de la flotte.
class ConducteurModel {
  const ConducteurModel({
    this.id,
    required this.nom,
    required this.prenom,
    required this.telephone,
    this.email = '',
    this.numeroPermis = '',
  });

  final int? id;
  final String nom;
  final String prenom;
  final String telephone;
  final String email;
  final String numeroPermis;

  String get nomComplet => '$prenom $nom'.trim();

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nom': nom.trim(),
      'prenom': prenom.trim(),
      'telephone': telephone.trim(),
      'email': email.trim().toLowerCase(),
      'numero_permis': numeroPermis.trim(),
    };
  }

  factory ConducteurModel.fromMap(Map<String, dynamic> map) {
    return ConducteurModel(
      id: map['id'] as int?,
      nom: (map['nom'] ?? '').toString(),
      prenom: (map['prenom'] ?? '').toString(),
      telephone: (map['telephone'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      numeroPermis: (map['numero_permis'] ?? '').toString(),
    );
  }

  ConducteurModel copyWith({
    int? id,
    String? nom,
    String? prenom,
    String? telephone,
    String? email,
    String? numeroPermis,
  }) {
    return ConducteurModel(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      prenom: prenom ?? this.prenom,
      telephone: telephone ?? this.telephone,
      email: email ?? this.email,
      numeroPermis: numeroPermis ?? this.numeroPermis,
    );
  }
}
