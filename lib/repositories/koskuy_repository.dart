import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_exception.dart';
import '../models/kos.dart';
import '../services/api_service.dart';

class Fetched<T> {
  final T data;
  final bool fromCache;
  final DateTime? savedAt;

  const Fetched(this.data, {this.fromCache = false, this.savedAt});
}

enum SubmitOutcome { created, alreadyRecorded, queued }

class SyncReport {
  int sent = 0;
  int failed = 0;
  int remaining = 0;
  bool offline = false;
}

class BookingDraft {
  final int kosId;
  final String kosTitle;
  final String bookingDate;
  final String? notes;
  final String clientRef;
  String? lastError;

  BookingDraft({
    required this.kosId,
    required this.kosTitle,
    required this.bookingDate,
    this.notes,
    String? clientRef,
    this.lastError,
  }) : clientRef = clientRef ?? _generateUuidV4();

  Map<String, dynamic> toJson() => {
        'kos_id': kosId,
        'kos_title': kosTitle,
        'booking_date': bookingDate,
        'notes': notes,
        'client_ref': clientRef,
        'last_error': lastError,
      };

  factory BookingDraft.fromJson(Map<String, dynamic> j) => BookingDraft(
        kosId: j['kos_id'] as int,
        kosTitle: (j['kos_title'] ?? 'Kos #${j['kos_id']}').toString(),
        bookingDate: j['booking_date'].toString(),
        notes: j['notes']?.toString(),
        clientRef: j['client_ref']?.toString(),
        lastError: j['last_error']?.toString(),
      );

  static String _generateUuidV4() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}

class KosKuyRepository {
  static const _kKosCache = 'cache_kos_list';
  static const _kBookingsCache = 'cache_my_bookings';
  static const _kBookingQueue = 'queue_booking_drafts';

  // =========================================================
  // 1. CACHE BACA: KATALOG KOS
  // =========================================================
  Future<Fetched<List<Kos>>> getKosList({
    String? search,
    String? genderType,
    String? minPrice,
    String? maxPrice,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final hasFilter = (search != null && search.isNotEmpty) ||
        (genderType != null && genderType.isNotEmpty) ||
        (minPrice != null && minPrice.isNotEmpty) ||
        (maxPrice != null && maxPrice.isNotEmpty);

    try {
      final list = await ApiService.getKosList(
        search: search,
        genderType: genderType,
        minPrice: minPrice,
        maxPrice: maxPrice,
      );

      if (!hasFilter) {
        await prefs.setString(
          _kKosCache,
          jsonEncode({
            'saved_at': DateTime.now().toIso8601String(),
            'data': list.map((k) => k.toJson()).toList(),
          }),
        );
      }

      return Fetched(list);
    } on TimeoutException {
      return _readKosCache(prefs);
    } on SocketException {
      return _readKosCache(prefs);
    } on http.ClientException {
      return _readKosCache(prefs);
    } on NetworkException {
      return _readKosCache(prefs);
    }
  }

  Fetched<List<Kos>> _readKosCache(SharedPreferences prefs) {
    final raw = prefs.getString(_kKosCache);
    if (raw == null) {
      throw const NetworkException(
        'Tidak ada koneksi internet dan belum ada data kos tersimpan.',
      );
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = (decoded['data'] as List)
        .map((e) => Kos.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return Fetched(
      list,
      fromCache: true,
      savedAt: DateTime.tryParse(decoded['saved_at'].toString()),
    );
  }

  // =========================================================
  // 2. CACHE BACA: RIWAYAT BOOKING
  // =========================================================
  Future<Fetched<List<dynamic>>> getMyBookings() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final list = await ApiService.getMyBookings();
      await prefs.setString(
        _kBookingsCache,
        jsonEncode({
          'saved_at': DateTime.now().toIso8601String(),
          'data': list,
        }),
      );
      return Fetched(list);
    } on TimeoutException {
      return _readBookingsCache(prefs);
    } on SocketException {
      return _readBookingsCache(prefs);
    } on http.ClientException {
      return _readBookingsCache(prefs);
    } on NetworkException {
      return _readBookingsCache(prefs);
    }
  }

  Fetched<List<dynamic>> _readBookingsCache(SharedPreferences prefs) {
    final raw = prefs.getString(_kBookingsCache);
    if (raw == null) {
      throw const NetworkException(
        'Sedang offline dan riwayat booking belum tersimpan di perangkat.',
      );
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return Fetched(
      decoded['data'] as List,
      fromCache: true,
      savedAt: DateTime.tryParse(decoded['saved_at'].toString()),
    );
  }

  // =========================================================
  // 3. ANTREAN TULIS OFFLINE & SINKRONISASI (IDEMPOTEN)
  // =========================================================
  Future<List<BookingDraft>> pendingBookings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kBookingQueue);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => BookingDraft.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveQueue(List<BookingDraft> drafts) async {
    final prefs = await SharedPreferences.getInstance();
    if (drafts.isEmpty) {
      await prefs.remove(_kBookingQueue);
    } else {
      await prefs.setString(
        _kBookingQueue,
        jsonEncode(drafts.map((e) => e.toJson()).toList()),
      );
    }
  }

  Future<void> removeDraft(String clientRef) async {
    final current = await pendingBookings();
    current.removeWhere((d) => d.clientRef == clientRef);
    await saveQueue(current);
  }

  Future<SubmitOutcome> submitBooking(BookingDraft draft) async {
    try {
      final res = await ApiService.bookKos(
        draft.kosId,
        draft.bookingDate,
        draft.notes,
        clientRef: draft.clientRef,
      );
      final msg = res['message']?.toString().toLowerCase() ?? '';
      if (msg.contains('sudah tercatat')) {
        return SubmitOutcome.alreadyRecorded;
      }
      return SubmitOutcome.created;
    } on NetworkException {
      final q = await pendingBookings();
      await saveQueue([...q, draft]);
      return SubmitOutcome.queued;
    }
  }

  Future<SyncReport> syncPending() async {
    final queue = await pendingBookings();
    final report = SyncReport();
    if (queue.isEmpty) return report;

    final remaining = <BookingDraft>[];
    for (var i = 0; i < queue.length; i++) {
      final draft = queue[i];
      if (draft.lastError != null) {
        remaining.add(draft);
        report.failed++;
        continue;
      }

      try {
        await ApiService.bookKos(
          draft.kosId,
          draft.bookingDate,
          draft.notes,
          clientRef: draft.clientRef,
        );
        report.sent++;
      } on NetworkException {
        report.offline = true;
        remaining.addAll(queue.sublist(i));
        break;
      } on UnauthorizedException {
        // Antrean dibiarkan utuh sampai pengguna login kembali
        rethrow;
      } on ValidationException catch (e) {
        final firstFieldErr =
            e.errors.values.expand((x) => x).cast<String?>().firstOrNull;
        draft.lastError = firstFieldErr ?? e.message;
        remaining.add(draft);
        report.failed++;
      } on ForbiddenException catch (e) {
        draft.lastError = e.message;
        remaining.add(draft);
        report.failed++;
      }
    }

    await saveQueue(remaining);
    report.remaining = remaining.length;
    return report;
  }
}