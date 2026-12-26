/// Modèle représentant un utilisateur de l'application.
/// Rôles pris en charge : gestionnaire, conducteur, administrateur, agent_station.
class UserModel {
  const UserModel({
    this.id,
    required this.nom,
    required this.prenom,
    this.adresse = '',
    this.telephone = '',
    required this.email,
    required this.role,
    this.uidDistant,
    this.conducteurId,
    this.passwordHash,
  });

  final int? id;
  final String nom;
  final String prenom;
  final String adresse;
  final String telephone;
  final String email;
  final String role;
  final String? uidDistant;
  final int? conducteurId;
  final String? passwordHash;

  String get nomComplet => '$prenom $nom'.trim();

  bool get isGestionnaireOuAdmin =>
      role == 'gestionnaire' || role == 'administrateur';

  bool get isConducteur => role == 'conducteur';

  bool get isAgentStation => role == 'agent_station';

  String get roleLabel {
    switch (role) {
      case 'gestionnaire':
        return 'Gestionnaire';
      case 'conducteur':
        return 'Conducteur';
      case 'administrateur':
        return 'Administrateur';
      case 'agent_station':
        return 'Agent de station';
      default:
        return role;
    }
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nom': nom,
      'prenom': prenom,
      'adresse': adresse,
      'telephone': telephone,
      'email': email.trim().toLowerCase(),
      'role': role,
      'uid_distant': uidDistant,
      'conducteur_id': conducteurId,
      'password_hash': passwordHash,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as int?,
      nom: (map['nom'] ?? '').toString(),
      prenom: (map['prenom'] ?? '').toString(),
      adresse: (map['adresse'] ?? '').toString(),
      telephone: (map['telephone'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      role: (map['role'] ?? 'conducteur').toString(),
      uidDistant: map['uid_distant']?.toString(),
      conducteurId: map['conducteur_id'] as int?,
      passwordHash: map['password_hash']?.toString(),
    );
  }

  factory UserModel.fromApiJson(Map<String, dynamic> json) {
    return UserModel(
      nom: (json['nom'] ?? '').toString(),
      prenom: (json['prenom'] ?? '').toString(),
      adresse: (json['adresse'] ?? '').toString(),
      telephone: (json['telephone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'conducteur').toString(),
      uidDistant: json['id']?.toString(),
      conducteurId: json['conducteur_id'] as int?,
    );
  }

  UserModel copyWith({
    int? id,
    String? nom,
    String? prenom,
    String? adresse,
    String? telephone,
    String? email,
    String? role,
    String? uidDistant,
    int? conducteurId,
    String? passwordHash,
  }) {
    return UserModel(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      prenom: prenom ?? this.prenom,
      adresse: adresse ?? this.adresse,
      telephone: telephone ?? this.telephone,
      email: email ?? this.email,
      role: role ?? this.role,
      uidDistant: uidDistant ?? this.uidDistant,
      conducteurId: conducteurId ?? this.conducteurId,
      passwordHash: passwordHash ?? this.passwordHash,
    );
  }
}
