import 'package:flutter/material.dart';

import '../main.dart';
import '../models/kos.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/cards/kos_card.dart';
import 'chat_screen.dart';
import 'conversations_screen.dart';
import 'create_kos_screen.dart';
import 'edit_kos_screen.dart';
import 'kos_monitoring_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onSwitchTab;

  const OwnerDashboardScreen({super.key, this.onSwitchTab});

  @override
  State<OwnerDashboardScreen> createState() => OwnerDashboardScreenState();
}

class OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  static const Color _rose50 = Color(0xFFFFF1F2);
  static const Color _rose200 = Color(0xFFFECDD3);
  static const Color _rose700 = Color(0xFFBE123C);

  late Future _meFuture;
  late Future<List<Kos>> _kosFuture;
  late Future<List> _bookingsFuture;

  String _bookingFilter = 'all'; // 'all' | 'pending' | 'confirmed' | 'canceled'
  final Set<int> _updatingBookingIds = <int>{};

  @override
  void initState() {
    super.initState();
    _initFutures();
  }

  void _initFutures() {
    _meFuture = ApiService.getMe()
        .then(
          (v) => v is Map
              ? Map<String, dynamic>.from(v)
              : <String, dynamic>{},
        )
        .catchError((_) => <String, dynamic>{});
    _kosFuture = ApiService.getKosList().catchError((_) => <Kos>[]);
    _bookingsFuture =
        ApiService.getOwnerBookings().catchError((_) => <dynamic>[]);
  }

  Future<void> refreshAll() async {
    setState(() {
      _initFutures();
    });
    await Future.wait([
      _meFuture,
      _kosFuture,
      _bookingsFuture,
    ]);
  }

  Future<void> refreshData() => refreshAll();

  void _goToTab(int index) {
    if (widget.onSwitchTab != null) {
      widget.onSwitchTab!(index);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => MainScreen(initialIndex: index),
        ),
      );
    }
  }

  void _openConversations() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ConversationsScreen(),
      ),
    );
  }

  void _openChatWithTenant({
    required Map<String, dynamic> userMap,
    required Map<String, dynamic> kosMap,
    required String tenantName,
    required String kosTitle,
  }) {
    final studentId =
        int.tryParse(userMap['id']?.toString() ?? '') ?? 0;
    final kosId =
        int.tryParse(kosMap['id']?.toString() ?? '') ?? 0;
    var ownerId =
        int.tryParse(kosMap['owner_id']?.toString() ?? '') ?? 0;

    if (ownerId <= 0) {
      final matched = _kosFuture;
      matched.then((list) {
        for (final item in list) {
          if (item.id == kosId && item.owner?.id != null) {
            ownerId = item.owner!.id;
            break;
          }
        }
      });
    }

    if (studentId <= 0 || kosId <= 0) {
      _showSnack(
        'Data penyewa atau kos belum lengkap untuk membuka chat.',
        isError: true,
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          kosId: kosId,
          ownerId: ownerId,
          studentId: studentId,
          recipientName: tenantName,
          listingTitle: kosTitle,
        ),
      ),
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isError ? const Color(0xFFDC2626) : KosKuyColors.ink900,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // Tetap tersedia bila tombol tambah kos diaktifkan kembali.
  // ignore: unused_element
  Future<void> _openCreateKos() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateKosScreen()),
    );
    if (created == true && mounted) {
      await refreshAll();
    }
  }

  Future<void> _openEditKos(Kos kos) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => EditKosScreen(kos: kos)),
    );
    if (updated == true && mounted) {
      await refreshAll();
    }
  }

  Future<void> _openMonitoringKos(Kos kos) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => KosMonitoringScreen(
          kosId: kos.id,
          kosTitle: kos.title,
        ),
      ),
    );
    if (!mounted) return;
    await refreshAll();
    if (changed == true && mounted) {
      _showSnack('Data monitoring "${kos.title}" diperbarui');
    }
  }

  Future<void> _updateBookingStatus(int bookingId, String status) async {
    if (bookingId <= 0 || _updatingBookingIds.contains(bookingId)) return;
    setState(() => _updatingBookingIds.add(bookingId));
    try {
      await ApiService.updateBookingStatus(
        bookingId: bookingId,
        status: status,
      );
      if (!mounted) return;
      _showSnack(
        status == 'confirmed' ? 'Booking dikonfirmasi' : 'Booking dibatalkan',
      );
      await refreshAll();
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _updatingBookingIds.remove(bookingId));
    }
  }

  List<Kos> _resolveMyKos(List<Kos> allKos, Map<String, dynamic> me) {
    final rawUserId = me['id'] ??
        (me['data'] is Map ? (me['data'] as Map)['id'] : null) ??
        (me['user'] is Map ? (me['user'] as Map)['id'] : null);

    if (rawUserId == null) return allKos;

    final userIdStr = rawUserId.toString();
    final owned = allKos
        .where(
          (k) => k.owner?.id != null && k.owner!.id.toString() == userIdStr,
        )
        .toList();

    return owned.isNotEmpty || me.isNotEmpty ? owned : allKos;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      body: RefreshIndicator(
        onRefresh: refreshAll,
        color: KosKuyColors.brand600,
        backgroundColor: Colors.white,
        child: FutureBuilder(
          future: _meFuture,
          builder: (context, meSnap) {
            final me = meSnap.data ?? const <String, dynamic>{};

            return FutureBuilder<List<Kos>>(
              future: _kosFuture,
              builder: (context, kosSnap) {
                return FutureBuilder<List>(
                  future: _bookingsFuture,
                  builder: (context, bookSnap) {
                    final allKos = kosSnap.data ?? const <Kos>[];
                    final myKos = _resolveMyKos(allKos, me);

                    final bookings = bookSnap.data ?? const [];
                    final pendingCount = bookings
                        .where(
                          (b) =>
                              b is Map &&
                              (b['status']?.toString() ?? 'pending')
                                      .toLowerCase() ==
                                  'pending',
                        )
                        .length;

                    final filteredBookings = _bookingFilter == 'all'
                        ? bookings.whereType().toList()
                        : bookings
                            .whereType()
                            .where(
                              (b) =>
                                  (b['status']?.toString() ?? 'pending')
                                      .toLowerCase() ==
                                  _bookingFilter,
                            )
                            .toList();

                    return SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildDarkHero(
                            totalKos: myKos.length,
                            totalBookings: bookings.length,
                            pendingBookings: pendingCount,
                          ),
                          const SizedBox(height: 24),
                          _buildBookingsSection(
                            bookings: filteredBookings,
                            isLoading: bookSnap.connectionState ==
                                    ConnectionState.waiting &&
                                !bookSnap.hasData,
                          ),
                          const SizedBox(height: 24),
                          _buildMyKosSection(
                            myKos: myKos,
                            isLoading: kosSnap.connectionState ==
                                    ConnectionState.waiting &&
                                !kosSnap.hasData,
                          ),
                          const SizedBox(height: 36),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. DARK HERO
  // ===========================================================================
  Widget _buildDarkHero({
    required int totalKos,
    required int totalBookings,
    required int pendingBookings,
  }) {
    return Container(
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
                    KosKuyColors.brand500.withValues(alpha: 0.25),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: KosKuyColors.brandGradient,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  KosKuyColors.brand600.withValues(alpha: 0.45),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.home_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'KosKuy',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: _openConversations,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Pesan',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            letterSpacing: -0.8,
                            color: Colors.white,
                          ),
                          children: [
                            TextSpan(text: 'Kelola '),
                            TextSpan(
                              text: 'Properti',
                              style: TextStyle(
                                color: Color(0xFF818CF8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Pantau unit kos, okupansi kamar, kondisi fasilitas, dan booking masuk.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: Color(0xFF9AA2B5),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _darkStatTile(
                              label: 'Total Unit',
                              value: '$totalKos',
                              accent: const Color(0xFF818CF8),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _darkStatTile(
                              label: 'Total Booking',
                              value: '$totalBookings',
                              accent: const Color(0xFF34D399),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _darkStatTile(
                              label: 'Pending',
                              value: '$pendingBookings',
                              accent: const Color(0xFFFBBF24),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _darkStatTile({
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

  // ===========================================================================
  // 2. BOOKING MASUK + FILTER PILL
  // ===========================================================================
  Widget _buildBookingsSection({
    required List bookings,
    required bool isLoading,
  }) {
    final preview = bookings.take(3).toList();
    final filterOptions = [
      (key: 'all', label: 'Semua'),
      (key: 'pending', label: 'Pending'),
      (key: 'confirmed', label: 'Confirmed'),
      (key: 'canceled', label: 'Canceled'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Booking Masuk',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: KosKuyColors.ink900,
                        letterSpacing: -0.4,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Pengajuan sewa terbaru dari calon penghuni',
                      style: TextStyle(
                        fontSize: 12,
                        color: KosKuyColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _goToTab(2),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Lihat semua',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: KosKuyColors.brand600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: filterOptions.map((opt) {
              final active = _bookingFilter == opt.key;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () => setState(() => _bookingFilter = opt.key),
                  borderRadius: BorderRadius.circular(999),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: active ? KosKuyColors.ink900 : Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active
                            ? KosKuyColors.ink900
                            : KosKuyColors.ink200,
                      ),
                    ),
                    child: Text(
                      opt.label,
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
        const SizedBox(height: 12),
        if (isLoading)
          const SizedBox(
            height: 120,
            child: Center(
              child: CircularProgressIndicator(color: KosKuyColors.brand600),
            ),
          )
        else if (preview.isEmpty)
          _emptyBox('Belum ada data booking pada kategori ini.')
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                for (int i = 0; i < preview.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _buildBookingCard(Map<String, dynamic>.from(preview[i])),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> b) {
    final rawId = b['id'];
    final bookingId =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    final userMap = b['user'] is Map
        ? Map<String, dynamic>.from(b['user'] as Map)
        : <String, dynamic>{};
    final kosMap = b['kos'] is Map
        ? Map<String, dynamic>.from(b['kos'] as Map)
        : <String, dynamic>{};

    final tenantName = userMap['name']?.toString() ?? 'Penyewa';
    final kosTitle = kosMap['title']?.toString() ?? 'Kos';
    final bookingDate = b['booking_date']?.toString() ?? '';
    final status = (b['status']?.toString() ?? 'pending').toLowerCase();
    final isUpdating = _updatingBookingIds.contains(bookingId);

    final badgeBg = status == 'confirmed'
        ? KosKuyColors.accent50
        : (status == 'canceled' ? _rose50 : KosKuyColors.sun50);
    final badgeFg = status == 'confirmed'
        ? KosKuyColors.accent700
        : (status == 'canceled' ? _rose700 : KosKuyColors.sun600);
    final badgeLabel = status == 'confirmed'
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tenantName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: KosKuyColors.ink900,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            kosTitle,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: KosKuyColors.brand700,
            ),
          ),
          if (bookingDate.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Masuk: $bookingDate',
              style: const TextStyle(
                fontSize: 12,
                color: KosKuyColors.ink500,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: () => _openChatWithTenant(
                  userMap: userMap,
                  kosMap: kosMap,
                  tenantName: tenantName,
                  kosTitle: kosTitle,
                ),
                icon: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 14,
                ),
                label: const Text(
                  'Chat',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: KosKuyColors.ink800,
                  backgroundColor: KosKuyColors.ink50,
                  side: const BorderSide(color: KosKuyColors.ink200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
              if (status == 'pending') ...[
                const SizedBox(width: 8),
                if (isUpdating)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: KosKuyColors.brand600,
                      ),
                    ),
                  )
                else ...[
                  ElevatedButton(
                    onPressed: () =>
                        _updateBookingStatus(bookingId, 'confirmed'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KosKuyColors.accent600,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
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
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: () =>
                        _updateBookingStatus(bookingId, 'canceled'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _rose700,
                      backgroundColor: _rose50,
                      side: const BorderSide(color: _rose200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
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
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. LISTING KOS SAYA (KOSCARD + AKSI MONITORING & EDIT)
  // ===========================================================================
  Widget _buildMyKosSection({
    required List<Kos> myKos,
    required bool isLoading,
  }) {
    final items = myKos.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Listing Kos Saya',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: KosKuyColors.ink900,
                        letterSpacing: -0.4,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Monitoring kamar, fasilitas, dan status properti',
                      style: TextStyle(
                        fontSize: 12,
                        color: KosKuyColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _goToTab(1),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Kelola semua',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: KosKuyColors.brand600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (isLoading)
          const SizedBox(
            height: 200,
            child: Center(
              child: CircularProgressIndicator(color: KosKuyColors.brand600),
            ),
          )
        else if (items.isEmpty)
          _emptyBox(
            'Belum ada properti kos terdaftar. Buka tab Kos untuk menambah unit.',
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    SizedBox(
                      width: 288,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _openMonitoringKos(items[i]),
                              child: KosCard(
                                kos: items[i],
                                showChat: false,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _openMonitoringKos(items[i]),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: KosKuyColors.brand700,
                                    backgroundColor: KosKuyColors.brand50,
                                    side: const BorderSide(
                                      color: KosKuyColors.brand100,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                  child: const Text(
                                    'Monitoring',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => _openEditKos(items[i]),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: KosKuyColors.ink900,
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: KosKuyColors.ink200,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                child: const Text(
                                  'Edit',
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
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _emptyBox(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: KosKuyColors.ink100),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: KosKuyColors.ink500),
        ),
      ),
    );
  }
}