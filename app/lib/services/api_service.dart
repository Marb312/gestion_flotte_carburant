import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Exception métier retournée par le client API REST.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.isNetworkError = false});

  final String message;
  final int? statusCode;
  final bool isNetworkError;

  @override
  String toString() => message;
}

/// Client HTTP centralisé communiquant avec l'API REST distante (Node.js + JWT).
class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  static const String _prefBaseUrl = 'api_base_url';
  static const String _prefToken = 'jwt_token';

  /// Adresse par défaut pour l'émulateur Android (modifiable dans les paramètres de l'app).
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:3000/api',
  );

  String _baseUrl = defaultBaseUrl;
  String? _token;

  String get baseUrl => _baseUrl;
  String? get token => _token;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _baseUrl = prefs.getString(_prefBaseUrl) ?? defaultBaseUrl;
    _token = prefs.getString(_prefToken);
  }

  Future<void> setBaseUrl(String url) async {
    var clean = url.trim();
    if (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    _baseUrl = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefBaseUrl, clean);
  }

  Future<void> setToken(String? token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    if (token == null || token.isEmpty) {
      await prefs.remove(_prefToken);
    } else {
      await prefs.setString(_prefToken, token);
    }
  }

  Map<String, String> _headers({bool auth = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth && _token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Future<bool> ping() async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/health'))
          .timeout(const Duration(seconds: 4));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<dynamic> get(String path, {bool auth = true}) async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl$path'), headers: _headers(auth: auth))
          .timeout(const Duration(seconds: 5));
      return _decodeResponse(res);
    } on TimeoutException {
      throw ApiException(
        'Délai d’attente dépassé : le serveur distant ne répond pas.',
        isNetworkError: true,
      );
    } on SocketException {
      throw ApiException(
        'Impossible de joindre le serveur API ($_baseUrl). Mode hors ligne actif.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw ApiException(
        'Serveur API injoignable ($_baseUrl). Mode hors ligne actif.',
        isNetworkError: true,
      );
    } on HttpException {
      throw ApiException(
        'Erreur de communication HTTP avec le serveur.',
        isNetworkError: true,
      );
    }
  }

  Future<dynamic> post(
    String path,
    Map<String, dynamic> body, {
    bool auth = true,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl$path'),
            headers: _headers(auth: auth),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 5));
      return _decodeResponse(res);
    } on TimeoutException {
      throw ApiException(
        'Délai d’attente dépassé : vérifiez la connexion au serveur API.',
        isNetworkError: true,
      );
    } on SocketException {
      throw ApiException(
        'Serveur API injoignable ($_baseUrl).',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw ApiException(
        'Serveur API injoignable ($_baseUrl).',
        isNetworkError: true,
      );
    } on HttpException {
      throw ApiException(
        'Erreur de communication HTTP avec le serveur.',
        isNetworkError: true,
      );
    }
  }

  dynamic _decodeResponse(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(res.body);
    }
    String message = 'Erreur du service distant (${res.statusCode}).';
    try {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['error'] != null) {
        message = data['error'].toString();
      }
    } catch (_) {
      // Garde le message générique
    }
    throw ApiException(message, statusCode: res.statusCode);
  }
}
