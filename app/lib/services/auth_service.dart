import 'package:shared_preferences/shared_preferences.dart';

import '../database/database_helper.dart';
import '../models/conducteur_model.dart';
import '../models/user_model.dart';
import 'api_service.dart';

/// Résultat d'une connexion (en ligne via JWT ou hors ligne via hash SQLite).
class AuthResult {
  const AuthResult({
    required this.user,
    required this.isOffline,
    this.infoMessage,
  });

  final UserModel user;
  final bool isOffline;
  final String? infoMessage;
}

/// Service d'authentification gérant JWT API REST, repli hors ligne SQLite et persistance de session.
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  static const String _prefUserEmail = 'session_user_email';
  static const String _prefOfflineMode = 'session_is_offline';

  UserModel? _currentUser;
  bool _isOfflineSession = false;

  UserModel? get currentUser => _currentUser;
  bool get isOfflineSession => _isOfflineSession;
  bool get isLoggedIn => _currentUser != null;

  /// Restaure la session enregistrée après redémarrage de l'application.
  Future<UserModel?> restoreSession() async {
    await ApiService.instance.init();
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_prefUserEmail);
    if (email == null || email.isEmpty) return null;

    final user = await DatabaseHelper.instance.getUserByEmail(email);
    if (user != null) {
      _currentUser = user;
      _isOfflineSession = prefs.getBool(_prefOfflineMode) ?? true;
    }
    return _currentUser;
  }

  /// Connexion hybride : tente d'abord l'API REST JWT ; si le serveur est injoignable,
  /// vérifie le mot de passe haché stocké dans SQLite.
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    try {
      final response = await ApiService.instance.post(
        '/auth/login',
        {'email': normalizedEmail, 'password': password},
        auth: false,
      ) as Map<String, dynamic>;

      final token = response['token'] as String;
      final apiUser = UserModel.fromApiJson(
        response['user'] as Map<String, dynamic>,
      );

      await ApiService.instance.setToken(token);
      final saved = await DatabaseHelper.instance.upsertUser(
        apiUser.copyWith(
          passwordHash: DatabaseHelper.hashPassword(password, normalizedEmail),
        ),
      );
      await _persistSession(saved.email, offline: false);
      _currentUser = saved;
      _isOfflineSession = false;

      return AuthResult(
        user: saved,
        isOffline: false,
        infoMessage: 'Connecté via API REST (jeton JWT actif).',
      );
    } on ApiException catch (e) {
      // Si l'API a répondu 401/400 (mauvais identifiants), ne pas contourner !
      if (!e.isNetworkError) {
        rethrow;
      }

      // Serveur inaccessible : tentative de connexion locale vérifiée par hash SHA-256 salé
      final localUser =
          await DatabaseHelper.instance.getUserByEmail(normalizedEmail);
      if (localUser == null) {
        throw ApiException(
          'Serveur API injoignable et aucun compte local correspondant. Connectez-vous d’abord en ligne ou utilisez un compte de démonstration.',
          isNetworkError: true,
        );
      }

      final expectedHash =
          DatabaseHelper.hashPassword(password, normalizedEmail);
      if (localUser.passwordHash != expectedHash) {
        throw ApiException(
          'Mot de passe incorrect (vérification locale hors ligne).',
        );
      }

      await _persistSession(localUser.email, offline: true);
      _currentUser = localUser;
      _isOfflineSession = true;

      return AuthResult(
        user: localUser,
        isOffline: true,
        infoMessage:
            'Mode hors ligne : authentification locale validée via SQLite.',
      );
    }
  }

  /// Inscription : crée le compte sur l'API REST si disponible, puis enregistre dans SQLite.
  Future<AuthResult> register({
    required String nom,
    required String prenom,
    required String adresse,
    required String telephone,
    required String email,
    required String password,
    required String role,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final passwordHash = DatabaseHelper.hashPassword(password, normalizedEmail);

    try {
      final response = await ApiService.instance.post(
        '/auth/register',
        {
          'nom': nom.trim(),
          'prenom': prenom.trim(),
          'adresse': adresse.trim(),
          'telephone': telephone.trim(),
          'email': normalizedEmail,
          'password': password,
          'role': role,
        },
        auth: false,
      ) as Map<String, dynamic>;

      final token = response['token'] as String;
      final apiUser = UserModel.fromApiJson(
        response['user'] as Map<String, dynamic>,
      );

      await ApiService.instance.setToken(token);
      final localConducteurId = await _ensureLocalConducteur(
        role: role,
        nom: nom,
        prenom: prenom,
        telephone: telephone,
        email: normalizedEmail,
        preferredId: apiUser.conducteurId,
      );

      final saved = await DatabaseHelper.instance.upsertUser(
        apiUser.copyWith(
          passwordHash: passwordHash,
          conducteurId: localConducteurId,
        ),
      );
      await _persistSession(saved.email, offline: false);
      _currentUser = saved;
      _isOfflineSession = false;

      return AuthResult(
        user: saved,
        isOffline: false,
        infoMessage: 'Compte créé sur l’API REST et enregistré localement.',
      );
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;

      final existing =
          await DatabaseHelper.instance.getUserByEmail(normalizedEmail);
      if (existing != null) {
        throw ApiException('Un compte existe déjà localement avec cet email.');
      }

      final localConducteurId = await _ensureLocalConducteur(
        role: role,
        nom: nom,
        prenom: prenom,
        telephone: telephone,
        email: normalizedEmail,
      );

      final localUser = await DatabaseHelper.instance.upsertUser(
        UserModel(
          nom: nom.trim(),
          prenom: prenom.trim(),
          adresse: adresse.trim(),
          telephone: telephone.trim(),
          email: normalizedEmail,
          role: role,
          conducteurId: localConducteurId,
          passwordHash: passwordHash,
        ),
      );
      await _persistSession(localUser.email, offline: true);
      _currentUser = localUser;
      _isOfflineSession = true;

      return AuthResult(
        user: localUser,
        isOffline: true,
        infoMessage:
            'Compte créé localement (hors ligne). Pensez à configurer l’API REST pour la synchronisation.',
      );
    }
  }

  Future<int?> _ensureLocalConducteur({
    required String role,
    required String nom,
    required String prenom,
    required String telephone,
    required String email,
    int? preferredId,
  }) async {
    if (role != 'conducteur') return preferredId;
    final list = await DatabaseHelper.instance.getConducteurs(query: email);
    if (list.isNotEmpty) return list.first.id;
    return DatabaseHelper.instance.insertConducteur(
      ConducteurModel(
        nom: nom.trim(),
        prenom: prenom.trim(),
        telephone: telephone.trim().isEmpty ? '77 000 00 00' : telephone.trim(),
        email: email.trim().toLowerCase(),
      ),
    );
  }

  Future<void> _persistSession(String email, {required bool offline}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUserEmail, email);
    await prefs.setBool(_prefOfflineMode, offline);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUserEmail);
    await prefs.remove(_prefOfflineMode);
    await ApiService.instance.setToken(null);
    _currentUser = null;
    _isOfflineSession = false;
  }
}
