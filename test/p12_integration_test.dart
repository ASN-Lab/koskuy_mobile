import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:koskuy_mobile/core/api_exception.dart';
import 'package:koskuy_mobile/models/kos.dart';
import 'package:koskuy_mobile/repositories/koskuy_repository.dart';
import 'package:koskuy_mobile/state/ui_state.dart';

class _OfflineHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    throw const SocketException('Simulasi perangkat sedang offline');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const secureStorageChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HttpOverrides.global = _OfflineHttpOverrides();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async {
      if (call.method == 'read') return 'mock_token_koskuy';
      return null;
    });
  });

  tearDown(() {
    HttpOverrides.global = null;
  });

  group('Pengujian Integrasi Client KosKuy (Pertemuan 12)', () {
    test('Skenario 1: Pemetaan ApiException untuk seluruh kode galat HTTP', () {
      const netErr = NetworkException();
      const unauthErr = UnauthorizedException();
      const forbidErr = ForbiddenException();
      const notFoundErr = NotFoundException();
      const valErr = ValidationException(
        'Data tidak valid',
        errors: {'booking_date': ['Tanggal sudah dibooking']},
      );
      const conflictErr = ConflictException('Konflik jadwal kamar');
      const rateErr = RateLimitException(
        'Terlalu banyak permintaan',
        retryAfterSeconds: 30,
      );
      const serverErr = ServerException();

      expect(netErr.message, contains('koneksi'));
      expect(unauthErr.message, contains('login kembali'));
      expect(forbidErr.message, contains('hak akses'));
      expect(notFoundErr.message, contains('tidak ditemukan'));
      expect(valErr.errors['booking_date']?.first, 'Tanggal sudah dibooking');
      expect(conflictErr, isA<ValidationException>());
      expect(rateErr.retryAfterSeconds, 30);
      expect(serverErr.message, contains('server'));
    });

    test('Skenario 2: Serialisasi toJson & fromJson model Kos untuk cache', () {
      final kos = Kos.fromJson({
        'id': 12,
        'title': 'Kos Melati Putra',
        'description': 'Dekat kampus UNTIDAR',
        'price_per_month': 750000,
        'gender_type': 'putra',
        'latitude': -7.4705,
        'longitude': 110.2177,
        'address': 'Jl. Kapten Suparman, Magelang',
        'is_available': true,
        'owner': {
          'id': 2,
          'name': 'Budi Santoso',
          'email': 'owner@koskuy.test',
          'phone': '08123456789',
        },
        'images': [
          {'id': 1, 'image_path': 'kos/1.jpg', 'url': 'https://example.com/1.jpg'}
        ],
        'facilities': [
          {'id': 1, 'facility_name': 'WiFi 100 Mbps'}
        ],
      });

      final jsonMap = kos.toJson();
      final restored = Kos.fromJson(jsonMap);

      expect(restored.id, 12);
      expect(restored.title, 'Kos Melati Putra');
      expect(restored.pricePerMonth, 750000);
      expect(restored.owner?.name, 'Budi Santoso');
      expect(restored.facilities.first.facilityName, 'WiFi 100 Mbps');
    });

    test('Skenario 3: Cache baca katalog kos terbaca saat perangkat offline', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'cache_kos_list',
        jsonEncode({
          'saved_at': '2026-12-17T08:00:00.000',
          'data': [
            {
              'id': 1,
              'title': 'Kos Anggrek Putri',
              'description': 'Kamar mandi dalam',
              'price_per_month': 850000,
              'gender_type': 'putri',
              'address': 'Mertoyudan, Magelang',
              'is_available': true,
            }
          ],
        }),
      );

      final repo = KosKuyRepository();
      final result = await repo.getKosList();

      expect(result.fromCache, isTrue);
      expect(result.savedAt, isNotNull);
      expect(result.data.length, 1);
      expect(result.data.first.title, 'Kos Anggrek Putri');
    });

    test('Skenario 4: Gagal memuat katalog kos saat offline dan cache kosong', () async {
      final repo = KosKuyRepository();
      expect(
        () => repo.getKosList(),
        throwsA(isA<NetworkException>()),
      );
    });

    test('Skenario 5: Cache riwayat booking terbaca saat perangkat offline', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'cache_my_bookings',
        jsonEncode({
          'saved_at': '2026-12-17T09:15:00.000',
          'data': [
            {
              'id': 101,
              'status': 'pending',
              'booking_date': '2026-12-20',
              'notes': 'Survei pagi',
              'kos': {'title': 'Kos Melati Putra', 'price_per_month': 750000},
            }
          ],
        }),
      );

      final repo = KosKuyRepository();
      final result = await repo.getMyBookings();

      expect(result.fromCache, isTrue);
      expect(result.data.length, 1);
      expect(result.data.first['id'], 101);
    });

    test('Skenario 6: Pembuatan UUID v4 client_ref unik pada setiap BookingDraft', () {
      final d1 = BookingDraft(
        kosId: 1,
        kosTitle: 'Kos Melati',
        bookingDate: '2026-12-21',
      );
      final d2 = BookingDraft(
        kosId: 1,
        kosTitle: 'Kos Melati',
        bookingDate: '2026-12-21',
      );

      expect(d1.clientRef.length, 36);
      expect(d2.clientRef.length, 36);
      expect(d1.clientRef, isNot(equals(d2.clientRef)));
    });

    test('Skenario 7: Penyimpanan antrean pengajuan booking saat offline', () async {
      final repo = KosKuyRepository();
      final draft = BookingDraft(
        kosId: 5,
        kosTitle: 'Kos Cempaka',
        bookingDate: '2026-12-25',
        notes: 'Masuk awal semester',
      );

      final outcome = await repo.submitBooking(draft);
      final queue = await repo.pendingBookings();

      expect(outcome, SubmitOutcome.queued);
      expect(queue.length, 1);
      expect(queue.first.clientRef, draft.clientRef);
      expect(queue.first.kosTitle, 'Kos Cempaka');
    });

    test('Skenario 8: Penghapusan item antrean berdasarkan client_ref', () async {
      final repo = KosKuyRepository();
      final d1 = BookingDraft(kosId: 1, kosTitle: 'Kos A', bookingDate: '2026-12-22');
      final d2 = BookingDraft(kosId: 2, kosTitle: 'Kos B', bookingDate: '2026-12-23');

      await repo.saveQueue([d1, d2]);
      await repo.removeDraft(d1.clientRef);

      final remaining = await repo.pendingBookings();
      expect(remaining.length, 1);
      expect(remaining.first.clientRef, d2.clientRef);
    });

    test('Skenario 9: Item antrean dengan lastError dilewati saat sinkronisasi', () async {
      final repo = KosKuyRepository();
      final invalidDraft = BookingDraft(
        kosId: 3,
        kosTitle: 'Kos Penuh',
        bookingDate: '2026-12-24',
        lastError: 'Tanggal booking sudah terisi',
      );

      await repo.saveQueue([invalidDraft]);
      final report = await repo.syncPending();

      expect(report.failed, 1);
      expect(report.sent, 0);
      expect(report.remaining, 1);
    });

    test('Skenario 10: Siklus transisi UiState (Idle -> Loading -> Success & Failure)', () {
      const UiState<List<String>> s1 = Idle();
      const UiState<List<String>> s2 = Loading();
      const UiState<List<String>> s3 = Success(['Kos A'], fromCache: true);
      const UiState<List<String>> s4 = Failure('Gagal memuat', previous: ['Kos A']);

      expect(s1, isA<Idle<List<String>>>());
      expect(s2, isA<Loading<List<String>>>());
      expect((s3 as Success<List<String>>).fromCache, isTrue);
      expect((s4 as Failure<List<String>>).previous, ['Kos A']);
    });
  });
}