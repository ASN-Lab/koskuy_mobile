import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import '../config/api_config.dart';
import 'auth_service.dart';

class PaymentService {
  static Future _getHeaders({
    bool isJson = false,
  }) async {
    final token = await AuthService.getToken();
    final headers = <String, String>{
      'Accept': 'application/json',
    };

    if (isJson) {
      headers['Content-Type'] = 'application/json';
    }

    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }

    return headers;
  }

  static Map<String, dynamic> _decodeBody(String body) {
    if (body.trim().isEmpty) {
      return <String, dynamic>{};
    }

    try {
      final decoded = json.decode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return <String, dynamic>{'data': decoded};
    } on FormatException {
      throw Exception(
        'Respons server tidak valid (bukan JSON). Periksa koneksi atau endpoint API.',
      );
    }
  }

  static String _extractErrorMessage(
    Map<String, dynamic> data,
    int statusCode,
    String fallback,
  ) {
    final message = data['message']?.toString().trim();
    if (message != null && message.isNotEmpty) {
      return message;
    }

    final errors = data['errors'];
    if (errors is Map) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty) {
          return value.first.toString();
        }
        if (value != null && value.toString().trim().isNotEmpty) {
          return value.toString().trim();
        }
      }
    }

    return '$fallback (HTTP $statusCode)';
  }

  static bool _isSuccess(int statusCode, Map<String, dynamic> data) {
    final statusOk = statusCode >= 200 && statusCode < 300;
    if (!statusOk) return false;
    if (data.containsKey('success')) {
      return data['success'] == true || data['success'] == 1;
    }
    return true;
  }

  static MediaType? _resolveMediaType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return MediaType('image', 'png');
    if (lower.endsWith('.webp')) return MediaType('image', 'webp');
    if (lower.endsWith('.gif')) return MediaType('image', 'gif');
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return MediaType('image', 'jpeg');
    }
    return MediaType('image', 'jpeg');
  }

  static Future initiatePayment(
    String type,
    int id,
    String method,
  ) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/payments');
    final response = await http.post(
      uri,
      headers: await _getHeaders(isJson: true),
      body: json.encode({
        'type': type,
        'id': id,
        'method': method,
      }),
    );

    final data = _decodeBody(response.body);
    if (_isSuccess(response.statusCode, data)) {
      return data;
    }

    throw Exception(
      _extractErrorMessage(data, response.statusCode, 'Gagal inisiasi pembayaran'),
    );
  }

  static Future uploadProof(
    String type,
    int id,
    XFile proofFile,
  ) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/payments/$id/proof');
    final request = http.MultipartRequest('POST', uri);

    final headers = await _getHeaders(isJson: false);
    request.headers.addAll(headers);

    request.fields['type'] = type;

    final bytes = await proofFile.readAsBytes();
    if (bytes.isEmpty) {
      throw Exception('File bukti transfer kosong atau tidak dapat dibaca.');
    }

    final filename = proofFile.name.trim().isNotEmpty
        ? proofFile.name.trim()
        : 'proof.jpg';

    request.files.add(
      http.MultipartFile.fromBytes(
        'proof',
        bytes,
        filename: filename,
        contentType: _resolveMediaType(filename),
      ),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    final data = _decodeBody(response.body);
    if (_isSuccess(response.statusCode, data)) {
      return data;
    }

    throw Exception(
      _extractErrorMessage(data, response.statusCode, 'Gagal mengunggah bukti'),
    );
  }

  static Future getPaymentStatus(
    String type,
    int id,
  ) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/payments/$type/$id');
    final response = await http.get(
      uri,
      headers: await _getHeaders(isJson: false),
    );

    final data = _decodeBody(response.body);
    if (_isSuccess(response.statusCode, data)) {
      return data;
    }

    throw Exception(
      _extractErrorMessage(
        data,
        response.statusCode,
        'Gagal memuat status pembayaran',
      ),
    );
  }
}