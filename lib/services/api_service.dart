import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../core/api_exception.dart';
import '../models/kos.dart';
import '../models/thrift.dart';
import 'auth_service.dart';

class ApiService {
  static const Duration _timeout = Duration(seconds: 10);

  /// Callback global ketika server mengembalikan HTTP 401 (token tidak valid / kedaluwarsa).
  static void Function()? onUnauthorized;

  // =========================================================
  // HEADER & HELPER
  // =========================================================

  static Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService.getToken();

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'Bearer ${token.trim()}',
    };
  }

  static Future<Map<String, String>> _getMultipartHeaders() async {
    final token = await AuthService.getToken();

    return {
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'Bearer ${token.trim()}',
    };
  }

  static const Map<String, String> _publicJsonHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  static String _extractRole(
    Map<String, dynamic> payload, {
    String fallback = 'student',
  }) {
    final user = payload['user'];
    if (user is Map && user['role'] != null) {
      final r = user['role'].toString().trim().toLowerCase();
      if (r.isNotEmpty) return r;
    }
    if (payload['role'] != null) {
      final r = payload['role'].toString().trim().toLowerCase();
      if (r.isNotEmpty) return r;
    }
    return fallback.trim().toLowerCase();
  }

  static Map<String, dynamic> _decode(String body) {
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
      throw const ServerException('Format respons server tidak valid');
    }
  }

  static String _errorMessage(
    Map<String, dynamic> data,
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

    return fallback;
  }

  static Map<String, List<String>> _extractFieldErrors(
    Map<String, dynamic> data,
  ) {
    final rawErrors = data['errors'];
    final fieldErrors = <String, List<String>>{};
    if (rawErrors is Map) {
      rawErrors.forEach((key, val) {
        if (val is List) {
          fieldErrors[key.toString()] = val.map((e) => e.toString()).toList();
        } else if (val != null) {
          fieldErrors[key.toString()] = [val.toString()];
        }
      });
    }
    return fieldErrors;
  }

  /// [handleUnauthorized] = false dipakai untuk login/register, supaya
  /// salah password (401) tidak memicu logout global.
  static Never _throwForStatus(
    http.Response response, {
    String? fallbackMessage,
    bool handleUnauthorized = true,
  }) {
    Map<String, dynamic> data = <String, dynamic>{};
    try {
      data = _decode(response.body);
    } catch (_) {}

    final msg = _errorMessage(
      data,
      fallbackMessage ?? 'Permintaan gagal (${response.statusCode})',
    );
    final fieldErrors = _extractFieldErrors(data);

    switch (response.statusCode) {
      case 401:
        if (handleUnauthorized) {
          AuthService.logout();
          onUnauthorized?.call();
        }
        throw UnauthorizedException(msg);
      case 403:
        throw ForbiddenException(msg);
      case 404:
        throw NotFoundException(msg);
      case 409:
        throw ConflictException(msg, errors: fieldErrors);
      case 422:
        throw ValidationException(msg, errors: fieldErrors);
      case 429:
        final retry = int.tryParse(response.headers['retry-after'] ?? '');
        throw RateLimitException(msg, retryAfterSeconds: retry);
      default:
        throw ServerException(msg);
    }
  }

  static Future<http.Response> _runRequest(
    Future<http.Response> Function() requestFn,
  ) async {
    try {
      return await requestFn().timeout(_timeout);
    } on TimeoutException {
      throw const NetworkException();
    } on SocketException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    }
  }

  /// Ambil list dari response yang bisa berupa pagination atau list biasa.
  static List<dynamic> _extractList(Map<String, dynamic> jsonResponse) {
    final raw = jsonResponse['data'];
    if (raw is Map) {
      return raw['data'] as List<dynamic>? ?? <dynamic>[];
    }
    return raw as List<dynamic>? ?? <dynamic>[];
  }

  static List<Map<String, dynamic>> _toMapList(List<dynamic> list) {
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Untuk endpoint yang bisa mengembalikan List langsung atau {data: [...]}.
  static List<Map<String, dynamic>> _parseFlexibleList(String body) {
    final decoded = json.decode(body);
    final List<dynamic> rawList = decoded is List
        ? decoded
        : (decoded is Map
            ? (decoded['data'] as List<dynamic>? ?? <dynamic>[])
            : <dynamic>[]);
    return _toMapList(rawList);
  }

  // =========================================================
  // PROFIL USER LOGIN (/me)
  // =========================================================

  static Future<Map<String, dynamic>> getMe() async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/me'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      final data = jsonResponse['data'];

      final userMap = data is Map
          ? Map<String, dynamic>.from(data)
          : Map<String, dynamic>.from(jsonResponse);

      if (userMap['role'] != null) {
        await AuthService.saveRole(
          userMap['role'].toString().trim().toLowerCase(),
        );
      }

      return userMap;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat profil (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> updateProfile({
    required String name,
    String? phone,
    String? password,
    String? passwordConfirmation,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      if (phone != null) 'phone': phone.trim(),
      if (password != null && password.isNotEmpty) ...{
        'password': password,
        'password_confirmation': passwordConfirmation ?? password,
      },
    };

    final response = await _runRequest(() async => http.put(
          Uri.parse('${ApiConfig.baseUrl}/me'),
          headers: await _getHeaders(),
          body: json.encode(body),
        ));

    final data = _decode(response.body);

    if (response.statusCode == 200 &&
        (data['success'] == true || data['data'] != null)) {
      final user = data['data'];
      if (user is Map) {
        return Map<String, dynamic>.from(user);
      }
      return data;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memperbarui profil (${response.statusCode})',
    );
  }

  // =========================================================
  // KOS
  // =========================================================

  static Future<List<Kos>> getKosList({
    String? search,
    String? genderType,
    String? minPrice,
    String? maxPrice,
  }) async {
    final queryParams = <String, String>{};

    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    if (genderType != null && genderType.isNotEmpty) {
      queryParams['gender_type'] = genderType;
    }

    if (minPrice != null && minPrice.isNotEmpty) {
      queryParams['min_price'] = minPrice;
    }

    if (maxPrice != null && maxPrice.isNotEmpty) {
      queryParams['max_price'] = maxPrice;
    }

    final uri = Uri.parse('${ApiConfig.baseUrl}/kos').replace(
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );

    final response = await _runRequest(() async => http.get(
          uri,
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      final data = _extractList(jsonResponse);

      return data
          .map((item) => Kos.fromJson(
                Map<String, dynamic>.from(item as Map),
              ))
          .toList();
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat daftar kos (${response.statusCode})',
    );
  }

  static Future<Kos> getKosDetail(int id) async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/kos/$id'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      final rawData = jsonResponse['data'];
      if (rawData is Map) {
        return Kos.fromJson(Map<String, dynamic>.from(rawData));
      }
      return Kos.fromJson(jsonResponse);
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Kos tidak ditemukan (${response.statusCode})',
    );
  }

  static Future<void> _attachImages(
    http.MultipartRequest request,
    List<XFile> images,
  ) async {
    for (final img in images) {
      final bytes = await img.readAsBytes();
      final filename = img.name.isNotEmpty ? img.name : 'kos_image.jpg';
      request.files.add(
        http.MultipartFile.fromBytes(
          'images[]',
          bytes,
          filename: filename,
        ),
      );
    }
  }

  static Future<Kos> createKos({
    required String title,
    required String description,
    required int pricePerMonth,
    required String genderType,
    required String address,
    double? latitude,
    double? longitude,
    int? totalRooms,
    bool isAvailable = true,
    List<XFile> images = const [],
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/kos');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(await _getMultipartHeaders());

    request.fields['title'] = title.trim();
    request.fields['description'] = description.trim();
    request.fields['price_per_month'] = pricePerMonth.toString();
    request.fields['gender_type'] = genderType.trim().toLowerCase();
    request.fields['address'] = address.trim();
    request.fields['is_available'] = isAvailable ? '1' : '0';
    if (totalRooms != null && totalRooms > 0) {
      request.fields['total_rooms'] = totalRooms.toString();
    }
    if (latitude != null) {
      request.fields['latitude'] = latitude.toString();
    }
    if (longitude != null) {
      request.fields['longitude'] = longitude.toString();
    }

    await _attachImages(request, images);

    final response = await _runRequest(() async {
      final streamed = await request.send();
      return http.Response.fromStream(streamed);
    });
    final data = _decode(response.body);

    if (response.statusCode == 201 || response.statusCode == 200) {
      final rawKos = data['data'];
      if (rawKos is Map) {
        return Kos.fromJson(Map<String, dynamic>.from(rawKos));
      }
      return Kos.fromJson(data);
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal mendaftarkan kos (${response.statusCode})',
    );
  }

  // =========================================================
  // THRIFT
  // =========================================================

  static Future<List<ThriftProduct>> getThriftList({
    String? search,
    String? categoryId,
  }) async {
    final queryParams = <String, String>{};

    if (search != null && search.isNotEmpty) {
      queryParams['search'] = search;
    }

    if (categoryId != null && categoryId.isNotEmpty) {
      queryParams['category_id'] = categoryId;
    }

    final uri = Uri.parse('${ApiConfig.baseUrl}/thrift').replace(
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );

    final response = await _runRequest(() async => http.get(
          uri,
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      final data = _extractList(jsonResponse);

      return data
          .map((item) => ThriftProduct.fromJson(
                Map<String, dynamic>.from(item as Map),
              ))
          .toList();
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat produk thrift (${response.statusCode})',
    );
  }

  static Future<ThriftProduct> getThriftDetail(int id) async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/thrift/$id'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      final rawData = jsonResponse['data'];
      if (rawData is Map) {
        return ThriftProduct.fromJson(Map<String, dynamic>.from(rawData));
      }
      return ThriftProduct.fromJson(jsonResponse);
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Produk tidak ditemukan (${response.statusCode})',
    );
  }

  // =========================================================
  // CATEGORIES
  // =========================================================

  static Future<List<Category>> getCategories() async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/categories'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      final List<dynamic> data =
          jsonResponse['data'] as List<dynamic>? ?? <dynamic>[];

      return data
          .map((item) => Category.fromJson(
                Map<String, dynamic>.from(item as Map),
              ))
          .toList();
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat kategori (${response.statusCode})',
    );
  }

  // =========================================================
  // LOGIN
  // =========================================================

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    final response = await _runRequest(() => http.post(
          Uri.parse('${ApiConfig.baseUrl}/login'),
          headers: _publicJsonHeaders,
          body: json.encode({
            'email': email,
            'password': password,
          }),
        ));

    final data = _decode(response.body);

    if (response.statusCode == 200 &&
        (data['success'] == true || data['data'] != null)) {
      final payload = data['data'];
      final mapPayload = payload is Map
          ? Map<String, dynamic>.from(payload)
          : Map<String, dynamic>.from(data);

      if (mapPayload['token'] != null) {
        await AuthService.saveToken(mapPayload['token'].toString());
      }

      final role = _extractRole(mapPayload, fallback: 'student');
      await AuthService.saveRole(role);
      return mapPayload;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Login gagal',
      handleUnauthorized: false,
    );
  }

  // =========================================================
  // REGISTER
  // =========================================================

  static Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
    String? phone, {
    String role = 'student',
  }) async {
    final response = await _runRequest(() => http.post(
          Uri.parse('${ApiConfig.baseUrl}/register'),
          headers: _publicJsonHeaders,
          body: json.encode({
            'name': name,
            'email': email,
            'password': password,
            'password_confirmation': password,
            'phone': phone,
            'role': role,
            'terms': true,
          }),
        ));

    final data = _decode(response.body);

    if ((response.statusCode == 201 || response.statusCode == 200) &&
        (data['success'] == true || data['data'] != null)) {
      final payload = data['data'];
      final mapPayload = payload is Map
          ? Map<String, dynamic>.from(payload)
          : Map<String, dynamic>.from(data);

      if (mapPayload['token'] != null) {
        await AuthService.saveToken(mapPayload['token'].toString());
      }

      final savedRole = _extractRole(mapPayload, fallback: role);
      await AuthService.saveRole(savedRole);
      return mapPayload;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Registrasi gagal',
      handleUnauthorized: false,
    );
  }

  // =========================================================
  // BOOKING KOS (MENDUKUNG IDEMPOTENCY client_ref)
  // =========================================================

  static Future<Map<String, dynamic>> bookKos(
    int kosId,
    String bookingDate,
    String? notes, {
    String? clientRef,
  }) async {
    final response = await _runRequest(() async => http.post(
          Uri.parse('${ApiConfig.baseUrl}/bookings'),
          headers: await _getHeaders(),
          body: json.encode({
            'kos_id': kosId,
            'booking_date': bookingDate,
            'notes': notes,
            if (clientRef != null) 'client_ref': clientRef,
          }),
        ));

    if (response.statusCode == 200 || response.statusCode == 201) {
      return _decode(response.body);
    }

    _throwForStatus(response, fallbackMessage: 'Gagal melakukan booking');
  }

  // =========================================================
  // RIWAYAT BOOKING
  // =========================================================

  static Future<List<dynamic>> getMyBookings() async {
    // Catatan: laporan backend menulis "/mybookings". Sesuaikan dengan
    // routes/api.php Anda jika berbeda.
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/my-bookings'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final data = _decode(response.body);
      return _extractList(data);
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat riwayat booking',
    );
  }

  // =========================================================
  // BATALKAN BOOKING
  // =========================================================

  static Future<void> cancelBooking(int id) async {
    final response = await _runRequest(() async => http.post(
          Uri.parse('${ApiConfig.baseUrl}/bookings/$id/cancel'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      return;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal membatalkan booking',
    );
  }

  // =========================================================
  // BELI PRODUK THRIFT
  // =========================================================

  static Future<void> buyThrift(int id) async {
    final response = await _runRequest(() async => http.post(
          Uri.parse('${ApiConfig.baseUrl}/thrift/$id/purchase'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200 || response.statusCode == 201) {
      return;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal membeli barang (${response.statusCode})',
    );
  }

  // =========================================================
  // RIWAYAT PEMBELIAN THRIFT
  // =========================================================

  static Future<List<dynamic>> getMyPurchases() async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/my-purchases'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final data = _decode(response.body);
      return _extractList(data);
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat riwayat pembelian',
    );
  }

  // =========================================================
  // BATALKAN PEMBELIAN THRIFT
  // =========================================================

  static Future<void> cancelPurchase(int productId) async {
    final response = await _runRequest(() async => http.post(
          Uri.parse('${ApiConfig.baseUrl}/thrift/$productId/cancel-purchase'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      return;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal membatalkan pembelian (${response.statusCode})',
    );
  }

  // =========================================================
  // ULASAN & RATING PRODUK THRIFT
  // =========================================================

  static Future<Map<String, dynamic>> getThriftReviews(int productId) async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/thrift/$productId/reviews'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      final data = jsonResponse['data'];
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return <String, dynamic>{
        'average_rating': 0.0,
        'total_reviews': 0,
        'reviews': <dynamic>[],
      };
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat ulasan (${response.statusCode})',
    );
  }

  static Future<void> submitThriftReview({
    required int productId,
    required int rating,
    String? comment,
  }) async {
    final response = await _runRequest(() async => http.post(
          Uri.parse('${ApiConfig.baseUrl}/thrift/$productId/reviews'),
          headers: await _getHeaders(),
          body: json.encode({
            'rating': rating,
            'comment': comment?.trim(),
          }),
        ));

    if (response.statusCode == 200 || response.statusCode == 201) {
      return;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal mengirim ulasan (${response.statusCode})',
    );
  }

  // =========================================================
  // OWNER: BOOKING MASUK
  // =========================================================

  static Future<List<Map<String, dynamic>>> getOwnerBookings() async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/owner/bookings'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      return _toMapList(_extractList(jsonResponse));
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat booking masuk (${response.statusCode})',
    );
  }

  static Future<void> updateBookingStatus({
    required int bookingId,
    required String status,
  }) async {
    final response = await _runRequest(() async => http.patch(
          Uri.parse('${ApiConfig.baseUrl}/bookings/$bookingId/status'),
          headers: await _getHeaders(),
          body: json.encode({'status': status}),
        ));

    if (response.statusCode == 200) return;

    _throwForStatus(
      response,
      fallbackMessage:
          'Gagal memperbarui status booking (${response.statusCode})',
    );
  }

  // =========================================================
  // OWNER: UPDATE & DELETE KOS
  // =========================================================

  static Future<Kos> updateKos({
    required int id,
    required String title,
    required String description,
    required int pricePerMonth,
    required String genderType,
    required String address,
    required bool isAvailable,
    double? latitude,
    double? longitude,
    List<XFile> images = const [],
  }) async {
    if (images.isEmpty) {
      final response = await _runRequest(() async => http.put(
            Uri.parse('${ApiConfig.baseUrl}/kos/$id'),
            headers: await _getHeaders(),
            body: json.encode({
              'title': title.trim(),
              'description': description.trim(),
              'price_per_month': pricePerMonth,
              'gender_type': genderType.trim().toLowerCase(),
              'address': address.trim(),
              'is_available': isAvailable,
              if (latitude != null) 'latitude': latitude,
              if (longitude != null) 'longitude': longitude,
            }),
          ));

      final data = _decode(response.body);
      if (response.statusCode == 200) {
        final rawKos = data['data'];
        if (rawKos is Map) {
          return Kos.fromJson(Map<String, dynamic>.from(rawKos));
        }
        return Kos.fromJson(data);
      }

      _throwForStatus(
        response,
        fallbackMessage: 'Gagal memperbarui kos (${response.statusCode})',
      );
    }

    // Ada gambar baru: pakai multipart + method spoofing (_method=PUT).
    final uri = Uri.parse('${ApiConfig.baseUrl}/kos/$id');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(await _getMultipartHeaders());

    request.fields['_method'] = 'PUT';
    request.fields['title'] = title.trim();
    request.fields['description'] = description.trim();
    request.fields['price_per_month'] = pricePerMonth.toString();
    request.fields['gender_type'] = genderType.trim().toLowerCase();
    request.fields['address'] = address.trim();
    request.fields['is_available'] = isAvailable ? '1' : '0';
    if (latitude != null) {
      request.fields['latitude'] = latitude.toString();
    }
    if (longitude != null) {
      request.fields['longitude'] = longitude.toString();
    }

    await _attachImages(request, images);

    final response = await _runRequest(() async {
      final streamed = await request.send();
      return http.Response.fromStream(streamed);
    });
    final data = _decode(response.body);

    if (response.statusCode == 200) {
      final rawKos = data['data'];
      if (rawKos is Map) {
        return Kos.fromJson(Map<String, dynamic>.from(rawKos));
      }
      return Kos.fromJson(data);
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memperbarui kos (${response.statusCode})',
    );
  }

  static Future<void> deleteKos(int id) async {
    final response = await _runRequest(() async => http.delete(
          Uri.parse('${ApiConfig.baseUrl}/kos/$id'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) return;

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal menghapus kos (${response.statusCode})',
    );
  }

  // =========================================================
  // OWNER: MONITORING KOS (KAMAR & FASILITAS)
  // =========================================================

  static Future<Map<String, dynamic>> getKosMonitoring(int kosId) async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/owner/kos/$kosId/monitoring'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      final jsonResponse = _decode(response.body);
      final data = jsonResponse['data'];
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return jsonResponse;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat data monitoring (${response.statusCode})',
    );
  }

  static Future<void> createKosRoom({
    required int kosId,
    required String roomName,
    String? tenantName,
    bool isOccupied = false,
  }) async {
    final body = <String, dynamic>{
      'room_name': roomName.trim(),
      if (tenantName != null && tenantName.trim().isNotEmpty)
        'tenant_name': tenantName.trim(),
      'is_occupied': isOccupied ? 1 : 0,
    };

    final response = await _runRequest(() async => http.post(
          Uri.parse('${ApiConfig.baseUrl}/owner/kos/$kosId/rooms'),
          headers: await _getHeaders(),
          body: json.encode(body),
        ));

    if (response.statusCode == 201 || response.statusCode == 200) return;

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal menambah kamar (${response.statusCode})',
    );
  }

  static Future<void> updateKosRoom({
    required int kosId,
    required int roomId,
    required String roomName,
    String? tenantName,
    required bool isOccupied,
  }) async {
    final body = <String, dynamic>{
      'room_name': roomName.trim(),
      'tenant_name': (tenantName != null && tenantName.trim().isNotEmpty)
          ? tenantName.trim()
          : null,
      'is_occupied': isOccupied ? 1 : 0,
    };

    final response = await _runRequest(() async => http.patch(
          Uri.parse('${ApiConfig.baseUrl}/owner/kos/$kosId/rooms/$roomId'),
          headers: await _getHeaders(),
          body: json.encode(body),
        ));

    if (response.statusCode == 200) return;

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memperbarui kamar (${response.statusCode})',
    );
  }

  static Future<void> deleteKosRoom({
    required int kosId,
    required int roomId,
  }) async {
    final response = await _runRequest(() async => http.delete(
          Uri.parse('${ApiConfig.baseUrl}/owner/kos/$kosId/rooms/$roomId'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) return;

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal menghapus kamar (${response.statusCode})',
    );
  }

  static Future<void> updateKosFacilityCondition({
    required int kosId,
    required int facilityId,
    required String conditionStatus,
    String? notes,
  }) async {
    final response = await _runRequest(() async => http.patch(
          Uri.parse(
            '${ApiConfig.baseUrl}/owner/kos/$kosId/facilities/$facilityId',
          ),
          headers: await _getHeaders(),
          body: json.encode({
            'condition_status': conditionStatus,
            'notes': (notes != null && notes.trim().isNotEmpty)
                ? notes.trim()
                : null,
          }),
        ));

    if (response.statusCode == 200) return;

    _throwForStatus(
      response,
      fallbackMessage:
          'Gagal memperbarui kondisi fasilitas (${response.statusCode})',
    );
  }

  // =========================================================
  // CHAT & CONVERSATIONS
  // =========================================================

  static Future<List<Map<String, dynamic>>> getConversations() async {
    final response = await _runRequest(() async => http.get(
          Uri.parse('${ApiConfig.baseUrl}/conversations'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      return _parseFlexibleList(response.body);
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat daftar chat (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> startConversation({
    required String listingType, // 'kos' atau 'thrift'
    required int listingId,
    required int ownerId,
    int? studentId,
  }) async {
    final response = await _runRequest(() async => http.post(
          Uri.parse('${ApiConfig.baseUrl}/conversations'),
          headers: await _getHeaders(),
          body: json.encode({
            'listing_type': listingType,
            'listing_id': listingId,
            'owner_id': ownerId,
            if (studentId != null) 'student_id': studentId,
          }),
        ));

    final data = _decode(response.body);
    if (response.statusCode == 200 || response.statusCode == 201) {
      final raw = data['data'];
      if (raw is Map) return Map<String, dynamic>.from(raw);
      return data;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal membuka obrolan (${response.statusCode})',
    );
  }

  static Future<List<Map<String, dynamic>>> getConversationMessages(
    int conversationId,
  ) async {
    final response = await _runRequest(() async => http.get(
          Uri.parse(
              '${ApiConfig.baseUrl}/conversations/$conversationId/messages'),
          headers: await _getHeaders(),
        ));

    if (response.statusCode == 200) {
      return _parseFlexibleList(response.body);
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal memuat pesan (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> sendConversationMessage({
    required int conversationId,
    required String body,
  }) async {
    final response = await _runRequest(() async => http.post(
          Uri.parse(
              '${ApiConfig.baseUrl}/conversations/$conversationId/messages'),
          headers: await _getHeaders(),
          body: json.encode({'body': body.trim()}),
        ));

    final data = _decode(response.body);
    if (response.statusCode == 200 || response.statusCode == 201) {
      final raw = data['data'];
      if (raw is Map) return Map<String, dynamic>.from(raw);
      return data;
    }

    _throwForStatus(
      response,
      fallbackMessage: 'Gagal mengirim pesan (${response.statusCode})',
    );
  }
}