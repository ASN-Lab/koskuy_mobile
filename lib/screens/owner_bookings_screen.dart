import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';

class OwnerBookingsScreen extends StatefulWidget {
  const OwnerBookingsScreen({super.key});

  @override
  State<OwnerBookingsScreen> createState() => OwnerBookingsScreenState();
}

class OwnerBookingsScreenState extends State<OwnerBookingsScreen> {
  static const Color _rose50 = Color(0xFFFFF1F2);
  static const Color _rose200 = Color(0xFFFECDD3);
  static const Color _rose700 = Color(0xFFBE123C);

  late Future<List> _bookingsFuture;
  List _cachedBookings = [];
  bool _hasLoadedOnce = false;

  String _selectedFilter = 'all'; // 'all' | 'pending' | 'confirmed' | 'canceled'
  final Set<int> _updatingIds = <int>{};

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  void _loadBookings() {
    _bookingsFuture = ApiService.getOwnerBookings().then((list) {
      if (mounted) {
        setState(() {
          _cachedBookings = List.from(list);
          _hasLoadedOnce = true;
        });
      }
      return list;
    });
  }

  Future<void> refreshBookings() async {
    setState(() => _loadBookings());
    try {
      await _bookingsFuture;
    } catch (_) {}
  }

  Future<void> refreshData() => refreshBookings();

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isError ? const Color(0xFFDC2626) : KosKuyColors.ink900,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Future<void> _confirmAndUpdateStatus({
    required int bookingId,
    required String status,
    required String tenantName,
  }) async {
    if (bookingId <= 0 || _updatingIds.contains(bookingId)) return;

    if (status == 'canceled') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Batalkan Booking?',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
              letterSpacing: -0.3,
            ),
          ),
          content: Text(
            'Pengajuan sewa dari "$tenantName" akan ditandai sebagai dibatalkan.',
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: KosKuyColors.ink600,
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(
                'Tutup',
                style: TextStyle(
                  color: KosKuyColors.ink600,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: _rose700,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Ya, Batalkan',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );

      if (confirm != true || !mounted) return;
    }

    setState(() => _updatingIds.add(bookingId));
    try {
      await ApiService.updateBookingStatus(
        bookingId: bookingId,
        status: status,
      );
      if (!mounted) return;
      _showSnack(
        status == 'confirmed'
            ? 'Booking "$tenantName" dikonfirmasi'
            : 'Booking "$tenantName" dibatalkan',
      );
      await refreshBookings();
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _updatingIds.remove(bookingId));
    }
  }

  String _statusOf(Map b) {
    return (b['status']?.toString() ?? 'pending').trim().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      body: RefreshIndicator(
        onRefresh: refreshBookings,
        color: KosKuyColors.brand600,
        backgroundColor: Colors.white,
        child: FutureBuilder<List>(
          future: _bookingsFuture,
          builder: (context, snap) {
            final isInitialLoading =
                snap.connectionState == ConnectionState.waiting &&
                    !_hasLoadedOnce;
            final rawList = snap.data ?? _cachedBookings;
            final allBookings = rawList.whereType().toList();

            final totalCount = allBookings.length;
            final pendingCount =
                allBookings.where((b) => _statusOf(b) == 'pending').length;
            final confirmedCount =
                allBookings.where((b) => _statusOf(b) == 'confirmed').length;

            final filtered = _selectedFilter == 'all'
                ? allBookings
                : allBookings
                    .where((b) => _statusOf(b) == _selectedFilter)
                    .toList();

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDarkHeader(
                    totalCount: totalCount,
                    pendingCount: pendingCount,
                    confirmedCount: confirmedCount,
                  ),
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                      child: isInitialLoading
                          ? _buildLoadingCard()
                          : (snap.hasError && !_hasLoadedOnce)
                              ? _buildErrorCard(snap.error!)
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildFilterBar(filtered.length),
                                    const SizedBox(height: 14),
                                    if (filtered.isEmpty)
                                      _buildEmptyCard(
                                        totalCount == 0
                                            ? 'Belum ada pengajuan booking masuk.'
                                            : 'Tidak ada data booking pada kategori ini.',
                                      )
                                    else
                                      for (int i = 0;
                                          i < filtered.length;
                                          i++) ...[
                                        if (i > 0) const SizedBox(height: 12),
                                        _buildBookingCard(filtered[i]),
                                      ],
                                  ],
                                ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDarkHeader({
    required int totalCount,
    required int pendingCount,
    required int confirmedCount,
  }) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFF0C1019),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0C1019),
            Color(0xFF141B2D),
            Color(0xFF171E36),
          ],
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(32),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -50,
            right: -40,
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    KosKuyColors.brand500.withValues(alpha: 0.24),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 52),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Booking Masuk',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.8,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tinjau dan konfirmasi pengajuan sewa dari calon penghuni.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: Color(0xFF9AA2B5),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _headerStatTile(
                          label: 'Total',
                          value: '$totalCount',
                          accent: const Color(0xFF818CF8),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _headerStatTile(
                          label: 'Pending',
                          value: '$pendingCount',
                          accent: const Color(0xFFFBBF24),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _headerStatTile(
                          label: 'Confirmed',
                          value: '$confirmedCount',
                          accent: const Color(0xFF34D399),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerStatTile({
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(int visibleCount) {
    final filters = [
      (key: 'all', label: 'Semua'),
      (key: 'pending', label: 'Pending'),
      (key: 'confirmed', label: 'Confirmed'),
      (key: 'canceled', label: 'Canceled'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: filters.map((f) {
                  final active = _selectedFilter == f.key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () => setState(() => _selectedFilter = f.key),
                      borderRadius: BorderRadius.circular(999),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? KosKuyColors.ink900
                              : KosKuyColors.ink50,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: active
                                ? KosKuyColors.ink900
                                : KosKuyColors.ink200,
                          ),
                        ),
                        child: Text(
                          f.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : KosKuyColors.ink700,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$visibleCount data',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: KosKuyColors.ink500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingCard(Map b) {
    final rawId = b['id'];
    final bookingId =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    final userMap = b['user'] is Map ? b['user'] as Map : const {};
    final kosMap = b['kos'] is Map ? b['kos'] as Map : const {};

    final tenantName = userMap['name']?.toString().trim().isNotEmpty == true
        ? userMap['name'].toString().trim()
        : 'Penyewa';
    final tenantPhone = userMap['phone']?.toString().trim() ?? '';
    final kosTitle = kosMap['title']?.toString().trim().isNotEmpty == true
        ? kosMap['title'].toString().trim()
        : 'Unit Kos';
    final bookingDate = b['booking_date']?.toString().trim() ?? '';
    final notes = b['notes']?.toString().trim() ?? '';
    final status = _statusOf(b);
    final isUpdating = _updatingIds.contains(bookingId);

    final badgeBg = status == 'confirmed'
        ? KosKuyColors.accent50
        : (status == 'canceled' ? _rose50 : KosKuyColors.sun50);
    final badgeFg = status == 'confirmed'
        ? KosKuyColors.accent700
        : (status == 'canceled' ? _rose700 : KosKuyColors.sun600);
    final badgeText = status == 'confirmed'
        ? 'Confirmed'
        : (status == 'canceled' ? 'Canceled' : 'Pending');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tenantName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: KosKuyColors.ink900,
                        letterSpacing: -0.2,
                      ),
                    ),
                    if (tenantPhone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'WhatsApp: $tenantPhone',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: KosKuyColors.ink500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            kosTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: KosKuyColors.brand700,
            ),
          ),
          if (bookingDate.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Tanggal masuk: $bookingDate',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: KosKuyColors.ink500,
              ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: KosKuyColors.ink50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: KosKuyColors.ink100),
              ),
              child: Text(
                'Catatan: $notes',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: KosKuyColors.ink600,
                ),
              ),
            ),
          ],
          const Divider(height: 22, color: KosKuyColors.ink100),
          if (isUpdating)
            const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: KosKuyColors.brand600,
                ),
              ),
            )
          else
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (status != 'confirmed')
                  ElevatedButton(
                    onPressed: () => _confirmAndUpdateStatus(
                      bookingId: bookingId,
                      status: 'confirmed',
                      tenantName: tenantName,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KosKuyColors.accent600,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Confirm',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (status != 'canceled')
                  OutlinedButton(
                    onPressed: () => _confirmAndUpdateStatus(
                      bookingId: bookingId,
                      status: 'canceled',
                      tenantName: tenantName,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _rose700,
                      side: const BorderSide(color: _rose200),
                      backgroundColor: _rose50,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 56),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: const Center(
        child: CircularProgressIndicator(color: KosKuyColors.brand600),
      ),
    );
  }

  Widget _buildErrorCard(Object error) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        children: [
          const Text(
            'Gagal memuat booking masuk',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            error.toString().replaceFirst('Exception: ', ''),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: KosKuyColors.ink500,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: refreshBookings,
            style: ElevatedButton.styleFrom(
              backgroundColor: KosKuyColors.brand600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            child: const Text(
              'Coba Lagi',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 13,
          color: KosKuyColors.ink500,
        ),
      ),
    );
  }
}