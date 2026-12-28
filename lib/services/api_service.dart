import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class ApiService {
  static const String _apiOverride = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_apiOverride.isNotEmpty) return _apiOverride;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'https://shush-gratify-quickness.ngrok-free.dev/kantin_online/api.php';
    }
    return 'http://127.0.0.1/kantin_online/api.php';
  }

  final int id;
  final String name;
  final String username;
  final String role;
  final String token;

  const ApiService({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    required this.token,
  });

  bool get isAdmin => role == 'admin';

  bool get isStand => role == 'stand';

  bool get isMahasiswa => role == 'mahasiswa';

  static Future<dynamic> _send(
    String action, {
    Map<String, dynamic> data = const {},
    String? token,
  }) async {
    debugPrint('API URL: $baseUrl');
    debugPrint('API ACTION: $action');
    final response = await http
        .post(
          Uri.parse(baseUrl),
          headers: {
            'Content-Type': 'application/json',
            'ngrok-skip-browser-warning': 'true',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            ...data,
            'action': action,
            if (token != null) 'token': token,
          }),
        )
        .timeout(const Duration(seconds: 15));

    final result = jsonDecode(response.body);
    debugPrint('API STATUS: ${response.statusCode}');
    debugPrint('API SUCCESS: ${result['success']}');

    if (result['success'] != true) {
      debugPrint('API ERROR: ${result['message']}');
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        result['success'] != true) {
      throw Exception(result['message'] ?? 'Terjadi kesalahan server');
    }

    return result['data'];
  }

  static Future<ApiService> login(String username, String password) async {
    final data = await _send(
      'login',
      data: {'username': username, 'password': password},
    );

    return ApiService(
      id: data['id'],
      name: data['name'],
      username: data['username'],
      role: data['role'],
      token: data['token'],
    );
  }

  static Future<ApiService> loginWithFirebase(String idToken) async {
    final data = await _send(
      'firebase_google_login',
      data: {'id_token': idToken},
    );

    return ApiService(
      id: data['id'],
      name: data['name'],
      username: data['username'],
      role: data['role'],
      token: data['token'],
    );
  }

  Future<dynamic> request(
    String action, {
    Map<String, dynamic> data = const {},
  }) {
    return _send(action, data: data, token: token);
  }

  Future<void> logout() async {
    await request('logout');
  }

  static Future<void> register({
    required String name,
    required String email,
    required String username,
    required String password,
  }) async {
    await _send(
      'register',
      data: {
        'name': name,
        'email': email,
        'username': username,
        'password': password,
      },
    );
  }
}
