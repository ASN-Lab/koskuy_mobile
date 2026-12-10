import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'auth_service.dart';

class ChatService {
  Future<String?> _getToken() async {
    final token = await AuthService.getToken();
    return token;
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await _getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token tidak ditemukan. Silakan login kembali.');
    }

    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  dynamic _decodeResponse(http.Response response) {
    final decoded = response.body.trim().isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map
          ? decoded['message']?.toString()
          : null;

      throw Exception(
        message ?? 'Request gagal (${response.statusCode}): ${response.body}',
      );
    }

    return decoded;
  }

  dynamic _unwrap(dynamic json) {
    if (json is Map && json.containsKey('data')) {
      return json['data'];
    }

    return json;
  }

  // Mengambil semua daftar percakapan milik user (mahasiswa & owner).
  Future<List<Map<String, dynamic>>> getConversations() async {
    final url = Uri.parse('${ApiConfig.baseUrl}/conversations');

    final response = await http.get(
      url,
      headers: await _getHeaders(),
    );

    final result = _unwrap(_decodeResponse(response));

    if (result is! List) {
      throw Exception('Format daftar percakapan dari server tidak valid.');
    }

    return result
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // Membuat atau mengambil percakapan yang sudah ada.
  Future<int> createKosConversation({
    required int kosId,
    required int ownerId,
    int? studentId,
  }) async {
    final url = Uri.parse('${ApiConfig.baseUrl}/conversations');

    final body = <String, dynamic>{
      'listing_type': 'kos',
      'listing_id': kosId,
      'owner_id': ownerId,
      if (studentId != null && studentId > 0) 'student_id': studentId,
    };

    final response = await http.post(
      url,
      headers: await _getHeaders(),
      body: jsonEncode(body),
    );

    final result = _unwrap(_decodeResponse(response));

    if (result is! Map || result['id'] == null) {
      throw Exception('ID percakapan tidak ditemukan dari server.');
    }

    return int.parse(result['id'].toString());
  }

  // Mengambil pesan berdasarkan ID percakapan.
  Future<List<Map<String, dynamic>>> getMessages(
    int conversationId,
  ) async {
    final url = Uri.parse(
      '${ApiConfig.baseUrl}/conversations/$conversationId/messages',
    );

    final response = await http.get(
      url,
      headers: await _getHeaders(),
    );

    final result = _unwrap(_decodeResponse(response));

    if (result is! List) {
      throw Exception('Format data pesan dari server tidak valid.');
    }

    return result
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // Mengirim pesan berdasarkan ID percakapan.
  Future<Map<String, dynamic>> sendMessage(
    int conversationId,
    String body,
  ) async {
    final url = Uri.parse(
      '${ApiConfig.baseUrl}/conversations/$conversationId/messages',
    );

    final response = await http.post(
      url,
      headers: await _getHeaders(),
      body: jsonEncode({
        'body': body,
      }),
    );

    final result = _unwrap(_decodeResponse(response));

    if (result is! Map) {
      throw Exception('Format respons pesan tidak valid.');
    }

    return Map<String, dynamic>.from(result);
  }
}
