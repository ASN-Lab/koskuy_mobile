
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'auth_service.dart';

class ProfileService {
  static Map<String, String> _headers(String token) {
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static Map<String, dynamic> _decodeResponse(
    http.Response response,
  ) {
    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      return {};
    } catch (_) {
      return {};
    }
  }

  static String _errorMessage(
    Map<String, dynamic> response,
    int statusCode,
  ) {
    if (response['errors'] is Map) {
      final errors = response['errors'] as Map;
      final messages = <String>[];

      for (final value in errors.values) {
        if (value is List) {
          messages.addAll(value.map((e) => e.toString()));
        }
      }

      if (messages.isNotEmpty) {
        return messages.join('\n');
      }
    }

    return response['message']?.toString() ??
        'Terjadi kesalahan ($statusCode)';
  }

  static Future<String> _getToken() async {
    final token = await AuthService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('UNAUTHORIZED');
    }

    return token;
  }

  // ==========================================
  // GET PROFILE
  // ==========================================

  static Future<Map<String, dynamic>> getProfile() async {
    final token = await _getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/me'),
      headers: _headers(token),
    );

    final jsonResponse = _decodeResponse(response);

    if (response.statusCode == 200) {
      final data = jsonResponse['data'] ?? jsonResponse;

      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }

      throw Exception('Format data profil tidak valid');
    }

    if (response.statusCode == 401) {
      await AuthService.logout();
      throw Exception('UNAUTHORIZED');
    }

    throw Exception(
      _errorMessage(jsonResponse, response.statusCode),
    );
  }

  // ==========================================
  // UPDATE PROFILE
  // ==========================================

  static Future<void> updateProfile({
    required String name,
    String? phone,
    String? password,
  }) async {
    final token = await _getToken();

    final body = <String, dynamic>{
      'name': name.trim(),
    };

    if (phone != null) {
      body['phone'] = phone.trim();
    }

    if (password != null && password.isNotEmpty) {
      body['password'] = password;
    }

    final response = await http.put(
      Uri.parse('${ApiConfig.baseUrl}/me'),
      headers: _headers(token),
      body: jsonEncode(body),
    );

    final jsonResponse = _decodeResponse(response);

    if (response.statusCode == 200) {
      return;
    }

    if (response.statusCode == 401) {
      await AuthService.logout();
      throw Exception('UNAUTHORIZED');
    }

    throw Exception(
      _errorMessage(jsonResponse, response.statusCode),
    );
  }
}
