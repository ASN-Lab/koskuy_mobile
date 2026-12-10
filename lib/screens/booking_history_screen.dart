import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';

class BookingHistoryScreen extends StatefulWidget {
  final int initialTab; // 0 = Booking Kos, 1 = Pembelian Thrift

  const BookingHistoryScreen({
    super.key,
    this.initialTab = 0,
  });

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Future<List<dynamic>> _bookingsFuture;
  late Future<List<dynamic>> _purchasesFuture;

  final Set<int> _cancelingBookings = {};
  final Set<int> _cancelingPurchases = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _bookingsFuture = ApiService.getMyBookings();
    _purchasesFuture = ApiService.getMyPurchases();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _refreshAll() {
    if (!mounted) return;
    setState(() {
      _bookingsFuture = ApiService.getMyBookings();
      _purchasesFuture = ApiService.getMyPurchases();
    });
  }

  Future<void> _refreshBookings() async {
    if (!mounted) return;
    final future = ApiService.getMyBookings();
    setState(() => _bookingsFuture = future);
    try {
      await future;
    } catch (_) {}
  }

  Future<void> _refreshPurchases() async {
    if (!mounted) return;
    final future = ApiService.getMyPurchases();
    setState(() => _purchasesFuture = future);
    try {
      await future;
    } catch (_) {}
  }

  String _formatPrice(dynamic rawPrice) {
    final price = int.tryParse(rawPrice?.toString() ?? '') ??
        double.tryParse(rawPrice?.toString() ?? '')?.toInt() ??
        0;
    return 'Rp ${price.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (match) => '.',
        )}';
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String message,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
            ),
          ),
          content: Text(
            message,
            style: const TextStyle(
              fontSize: 13,
              color: KosKuyColors.ink600,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Tidak',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: KosKuyColors.ink600,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Ya, Batalkan',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showSnack(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? Colors.red.shade700 : KosKuyColors.accent600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Future<void> _cancel(int id) async {
    if (_cancelingBookings.contains(id)) return;

    final confirmed = await _showConfirmDialog(
      title: 'Batalkan Booking?',
      message: 'Apakah kamu yakin ingin membatalkan pengajuan booking kos ini?',
    );

    if (confirmed != true || !mounted) return;

    setState(() => _cancelingBookings.add(id));

    try {
      await ApiService.cancelBooking(id);
      _showSnack('Booking berhasil dibatalkan.', isError: false);
      _refreshAll();
    } catch (e) {
      final errorMessage = e.toString().replaceFirst('Exception: ', '');
      _showSnack(errorMessage, isError: true);
    } finally {
      if (mounted) {
        setState(() => _cancelingBookings.remove(id));
      }
    }
  }

  Future<void> _cancelPurchase(int productId, String title) async {
    if (_cancelingPurchases.contains(productId)) return;

    final confirmed = await _showConfirmDialog(
      title: 'Batalkan Pesanan?',
      message:
          'Apakah kamu yakin ingin membatalkan pesanan thrift "$title"?',
    );

    if (confirmed != true || !mounted) return;

    setState(() => _cancelingPurchases.add(productId));

    try {
      await ApiService.cancelPurchase(productId);
      _showSnack('Pesanan thrift berhasil dibatalkan.', isError: false);
      _refreshPurchases();
    } catch (e) {
      final errorMessage = e.toString().replaceFirst('Exception: ', '');
      _showSnack(errorMessage, isError: true);
    } finally {
      if (mounted) {
        setState(() => _cancelingPurchases.remove(productId));
      }
    }
  }

  void _openPayment({
    required String type,
    required int id,
    required String title,
  }) {
    Navigator.pushNamed(
      context,
      '/payment',
      arguments: {
        'type': type,
        'id': id,
        'title': title,
      },
    ).then((_) => _refreshAll());
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
        return KosKuyColors.accent600;
      case 'canceled':
      case 'cancelled':
        return const Color(0xFFE11D48);
      case 'pending':
        return const Color(0xFFD97706);
      default:
        return KosKuyColors.ink600;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
        return 'DIKONFIRMASI';
      case 'canceled':
      case 'cancelled':
        return 'DIBATALKAN';
      case 'pending':
        return 'MENUNGGU KONFIRMASI';
      default:
        return status.toUpperCase();
    }
  }

  Widget _buildBackButton() {
    return Padding(
      padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 0,
        child: InkWell(
          onTap: () => Navigator.maybePop(context),
          customBorder: const CircleBorder(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: KosKuyColors.ink200),
              boxShadow: KosKuyColors.shadowSoft,
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              size: 20,
              color: KosKuyColors.ink900,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 110),
        Icon(icon, size: 68, color: KosKuyColors.ink300),
        const SizedBox(height: 16),
        Center(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: KosKuyColors.ink500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState(Object error, VoidCallback onRetry) {
    final cleanError = error.toString().replaceFirst('Exception: ', '');
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 110),
        const Icon(
          Icons.cloud_off_outlined,
          size: 64,
          color: Color(0xFFE11D48),
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Gagal Memuat Riwayat',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            cleanError,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: KosKuyColors.ink500,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text(
              'Coba Lagi',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: KosKuyColors.brand600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBookingCard(dynamic booking) {
    final int? id = int.tryParse(booking['id']?.toString() ?? '');
    final kos = booking['kos'];
    final String kosTitle = kos is Map
        ? (kos['title']?.toString() ?? 'Kos tanpa nama')
        : 'Informasi kos tidak tersedia';
    final String? kosPrice = kos is Map && kos['price_per_month'] != null
        ? '${_formatPrice(kos['price_per_month'])} / bulan'
        : null;

    final String status = booking['status']?.toString() ?? 'pending';
    final Color color = _statusColor(status);
    final bool isPending = status.toLowerCase() == 'pending';
    final bool isConfirmed = status.toLowerCase() == 'confirmed';
    final bool isCanceling = id != null && _cancelingBookings.contains(id);

    final String bookingDate = (booking['booking_date'] == null ||
            booking['booking_date'].toString().isEmpty)
        ? '-'
        : booking['booking_date'].toString();
    final String? notes = booking['notes']?.toString().trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: KosKuyColors.brand50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.home_work_outlined,
                  color: KosKuyColors.brand600,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kosTitle,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: KosKuyColors.ink900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      kosPrice != null
                          ? 'Booking #${booking['id'] ?? '-'} • $kosPrice'
                          : 'Booking #${booking['id'] ?? '-'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: KosKuyColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: KosKuyColors.ink100),
          const SizedBox(height: 12),
          _buildInfoRow(
            Icons.calendar_today_outlined,
            'Tanggal Booking',
            bookingDate,
          ),
          if (notes != null && notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildInfoRow(
              Icons.notes_outlined,
              'Catatan',
              notes,
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Status Booking',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: KosKuyColors.ink500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _statusLabel(status),
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w800,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isPending && id != null)
                TextButton.icon(
                  onPressed: isCanceling ? null : () => _cancel(id),
                  icon: isCanceling
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFE11D48),
                          ),
                        )
                      : const Icon(Icons.cancel_outlined, size: 17),
                  label: Text(
                    isCanceling ? 'Memproses...' : 'Batalkan',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFE11D48),
                  ),
                ),
              if (isConfirmed && id != null)
                ElevatedButton.icon(
                  onPressed: () => _openPayment(
                    type: 'booking',
                    id: id,
                    title: kosTitle,
                  ),
                  icon: const Icon(Icons.payments_outlined, size: 16),
                  label: const Text(
                    'Bayar Sekarang',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: KosKuyColors.brand600,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPurchaseCard(dynamic item) {
    final int? id = int.tryParse(item['id']?.toString() ?? '');
    final String title = item['title']?.toString() ?? 'Produk Thrift';
    final String condition = item['condition_status']?.toString() ?? '-';
    final String priceLabel = _formatPrice(item['price']);
    final bool isCanceling = id != null && _cancelingPurchases.contains(id);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: KosKuyColors.accent50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.shopping_bag_outlined,
                  color: KosKuyColors.accent600,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: KosKuyColors.ink900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$priceLabel • Kondisi: $condition',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: KosKuyColors.accent600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: KosKuyColors.ink100),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: KosKuyColors.accent50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'PESANAN THRIFT',
                  style: TextStyle(
                    color: KosKuyColors.accent600,
                    fontWeight: FontWeight.w800,
                    fontSize: 10.5,
                  ),
                ),
              ),
              const Spacer(),
              if (id != null) ...[
                TextButton.icon(
                  onPressed:
                      isCanceling ? null : () => _cancelPurchase(id, title),
                  icon: isCanceling
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFE11D48),
                          ),
                        )
                      : const Icon(Icons.cancel_outlined, size: 17),
                  label: Text(
                    isCanceling ? 'Memproses...' : 'Batalkan',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFE11D48),
                  ),
                ),
                const SizedBox(width: 4),
                ElevatedButton.icon(
                  onPressed: isCanceling
                      ? null
                      : () => _openPayment(
                            type: 'thrift',
                            id: id,
                            title: title,
                          ),
                  icon: const Icon(Icons.receipt_outlined, size: 16),
                  label: const Text(
                    'Detail Pembayaran',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: KosKuyColors.accent600,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: KosKuyColors.ink400),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: KosKuyColors.ink500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: KosKuyColors.ink800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBookingsTab() {
    return RefreshIndicator(
      color: KosKuyColors.brand600,
      onRefresh: _refreshBookings,
      child: FutureBuilder<List<dynamic>>(
        future: _bookingsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: KosKuyColors.brand600),
            );
          }
          if (snapshot.hasError) {
            return _buildErrorState(snapshot.error!, _refreshBookings);
          }
          final bookings = snapshot.data ?? [];
          if (bookings.isEmpty) {
            return _buildEmptyState(
              icon: Icons.event_busy_outlined,
              title: 'Belum Ada Booking Kos',
              subtitle:
                  'Booking kamar kos yang kamu ajukan akan muncul di tab ini.',
            );
          }
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: bookings.length,
            itemBuilder: (context, index) => _buildBookingCard(bookings[index]),
          );
        },
      ),
    );
  }

  Widget _buildPurchasesTab() {
    return RefreshIndicator(
      color: KosKuyColors.accent600,
      onRefresh: _refreshPurchases,
      child: FutureBuilder<List<dynamic>>(
        future: _purchasesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: KosKuyColors.accent600),
            );
          }
          if (snapshot.hasError) {
            return _buildErrorState(snapshot.error!, _refreshPurchases);
          }
          final purchases = snapshot.data ?? [];
          if (purchases.isEmpty) {
            return _buildEmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Belum Ada Pembelian Thrift',
              subtitle:
                  'Barang thrift yang kamu beli akan tercatat di tab ini.',
            );
          }
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: purchases.length,
            itemBuilder: (context, index) =>
                _buildPurchaseCard(purchases[index]),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: KosKuyColors.ink900,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leadingWidth: 64,
        leading: _buildBackButton(),
        bottom: TabBar(
          controller: _tabController,
          labelColor: KosKuyColors.brand600,
          unselectedLabelColor: KosKuyColors.ink500,
          indicatorColor: KosKuyColors.brand600,
          indicatorWeight: 2.5,
          labelStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
          tabs: const [
            Tab(text: 'Booking Kos'),
            Tab(text: 'Pembelian Thrift'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildBookingsTab(),
          _buildPurchasesTab(),
        ],
      ),
    );
  }
}