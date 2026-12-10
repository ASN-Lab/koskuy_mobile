import 'package:flutter/material.dart';
import '../services/notification_service.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  static const Color _ink950 = Color(0xFF0C1019);
  static const Color _ink900 = Color(0xFF171C2B);
  static const Color _ink700 = Color(0xFF3B4358);
  static const Color _ink600 = Color(0xFF515A72);
  static const Color _ink500 = Color(0xFF6F7891);
  static const Color _ink400 = Color(0xFF9AA2B5);
  static const Color _ink200 = Color(0xFFE0E3EA);
  static const Color _ink100 = Color(0xFFEEF0F4);
  static const Color _ink50 = Color(0xFFF7F8FA);

  static const Color _brand50 = Color(0xFFEEF2FF);
  static const Color _brand100 = Color(0xFFE0E7FF);
  static const Color _brand600 = Color(0xFF4F46E5);
  static const Color _brand700 = Color(0xFF4338CA);

  static const Color _accent50 = Color(0xFFECFDF5);
  static const Color _accent600 = Color(0xFF059669);
  static const Color _accent700 = Color(0xFF047857);

  late Future<List<dynamic>> _future;
  bool _isMarkingAll = false;
  final Set<dynamic> _updatingIds = <dynamic>{};

  @override
  void initState() {
    super.initState();
    _future = NotificationService.getNotifications();
  }

  Future<void> _refresh() async {
    setState(() {
      _future = NotificationService.getNotifications();
    });
    try {
      await _future;
    } catch (_) {}
  }

  Future<void> _open(Map<dynamic, dynamic> n) async {
    final id = n['id'];
    if (n['read_at'] != null || id == null || _updatingIds.contains(id)) {
      return;
    }
    setState(() => _updatingIds.add(id));
    try {
      await NotificationService.markAsRead(id);
      if (!mounted) return;
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menandai notifikasi: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingIds.remove(id));
      }
    }
  }

  Future<void> _markAllAsRead(List<dynamic> notifications) async {
    if (_isMarkingAll) return;
    final unreadItems = notifications.where((item) {
      if (item is! Map) return false;
      return item['read_at'] == null && item['id'] != null;
    }).toList();
    if (unreadItems.isEmpty) return;

    setState(() => _isMarkingAll = true);
    try {
      for (final item in unreadItems) {
        final map = item as Map;
        await NotificationService.markAsRead(map['id']);
      }
      if (!mounted) return;
      await _refresh();
    } finally {
      if (mounted) {
        setState(() => _isMarkingAll = false);
      }
    }
  }

  IconData _icon(String? type) {
    switch (type) {
      case 'booking':
        return Icons.home_work_outlined;
      case 'booking_status':
        return Icons.event_available_rounded;
      case 'purchase':
        return Icons.shopping_bag_outlined;
      case 'payment':
        return Icons.payments_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '';
    final str = raw.toString().replaceFirst('T', ' ').trim();
    if (str.length >= 16) return str.substring(0, 16);
    return str;
  }

  PreferredSizeWidget _buildTopBar(bool hasUnread) {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 6,
      leadingWidth: 56,
      leading: Center(
        child: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: InkWell(
            onTap: () => Navigator.of(context).maybePop(),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _ink50,
                shape: BoxShape.circle,
                border: Border.all(color: _ink200),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: _ink950,
                size: 19,
              ),
            ),
          ),
        ),
      ),
      title: const Text(
        'Notifikasi',
        style: TextStyle(
          color: _ink950,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      actions: [
        if (hasUnread)
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: TextButton(
              onPressed: _isMarkingAll
                  ? null
                  : () async {
                      final list = await _future;
                      await _markAllAsRead(list);
                    },
              style: TextButton.styleFrom(
                foregroundColor: _brand700,
                backgroundColor: _brand50,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: _isMarkingAll
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _brand600,
                      ),
                    )
                  : const Text(
                      'Tandai dibaca',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: _ink100),
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 90),
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _ink100),
          ),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: _accent50,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.notifications_off_outlined,
                  size: 28,
                  color: _accent700,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Belum ada notifikasi',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _ink900,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Informasi pesanan, status booking kos, dan pembaruan transaksi akan muncul di sini.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: _ink500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState(Object error) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 80),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _ink100),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 32,
                color: Color(0xFFDC2626),
              ),
              const SizedBox(height: 10),
              const Text(
                'Gagal memuat notifikasi',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _ink900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: _ink500),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _refresh,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brand600,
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
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        final notifications = snapshot.data ?? const [];
        final hasUnread = notifications.any(
          (item) => item is Map && item['read_at'] == null,
        );

        if (snapshot.hasError &&
            snapshot.error.toString().contains('UNAUTHORIZED')) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
          });
        }

        return Scaffold(
          backgroundColor: _ink50,
          appBar: _buildTopBar(hasUnread),
          body: RefreshIndicator(
            color: _accent600,
            backgroundColor: Colors.white,
            onRefresh: _refresh,
            child: snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData
                ? const Center(
                    child: CircularProgressIndicator(color: _accent600),
                  )
                : snapshot.hasError
                    ? _buildErrorState(snapshot.error!)
                    : notifications.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                            itemCount: notifications.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final raw = notifications[index];
                              final n = raw is Map ? raw : <String, dynamic>{};
                              final unread = n['read_at'] == null;
                              final isUpdating =
                                  _updatingIds.contains(n['id']);
                              final timeText = _formatDate(n['created_at']);

                              return Material(
                                color: unread ? _brand50 : Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                child: InkWell(
                                  onTap: isUpdating ? null : () => _open(n),
                                  borderRadius: BorderRadius.circular(18),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: unread ? _brand100 : _ink100,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF101828)
                                              .withValues(alpha: 0.03),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            color: unread
                                                ? _brand600
                                                : _ink100,
                                            borderRadius:
                                                BorderRadius.circular(13),
                                          ),
                                          child: Icon(
                                            _icon(n['type']?.toString()),
                                            size: 20,
                                            color: unread
                                                ? Colors.white
                                                : _ink600,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      n['title']?.toString() ??
                                                          '',
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight: unread
                                                            ? FontWeight.w800
                                                            : FontWeight.w700,
                                                        color: _ink900,
                                                      ),
                                                    ),
                                                  ),
                                                  if (unread) ...[
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      width: 8,
                                                      height: 8,
                                                      decoration:
                                                          const BoxDecoration(
                                                        color: _brand600,
                                                        shape:
                                                            BoxShape.circle,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              if ((n['body']?.toString() ?? '')
                                                  .isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  n['body'].toString(),
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    height: 1.45,
                                                    color: _ink700,
                                                  ),
                                                ),
                                              ],
                                              if (timeText.isNotEmpty) ...[
                                                const SizedBox(height: 6),
                                                Text(
                                                  timeText,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                    color: _ink400,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        );
      },
    );
  }
}