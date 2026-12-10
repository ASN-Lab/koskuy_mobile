import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/kos.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'create_kos_screen.dart';
import 'edit_kos_screen.dart';
import 'kos_monitoring_screen.dart';

class OwnerKosScreen extends StatefulWidget {
  const OwnerKosScreen({super.key});

  @override
  State<OwnerKosScreen> createState() => OwnerKosScreenState();
}

class OwnerKosScreenState extends State<OwnerKosScreen> {
  static const Color _rose50 = Color(0xFFFFF1F2);
  static const Color _rose200 = Color(0xFFFECDD3);
  static const Color _rose700 = Color(0xFFBE123C);

  late Future _meFuture;
  late Future<List<Kos>> _kosFuture;

  var _cachedKosList = <Kos>[];
  bool _hasLoadedOnce = false;
  final Set<int> _deletingIds = <int>{};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    _meFuture = ApiService.getMe()
        .then(
          (v) => v is Map
              ? Map<String, dynamic>.from(v)
              : <String, dynamic>{},
        )
        .catchError((_) => <String, dynamic>{});

    _kosFuture = ApiService.getKosList().then((list) {
      if (mounted) {
        setState(() {
          _cachedKosList = List<Kos>.from(list);
          _hasLoadedOnce = true;
        });
      }
      return list;
    });
  }

  Future<void> refreshData() async {
    setState(() => _loadData());
    await Future.wait([
      _meFuture.then<void>((_) {}, onError: (_) {}),
      _kosFuture.then<void>((_) {}, onError: (_) {}),
    ]);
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

  Future<void> _openCreateKos() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateKosScreen()),
    );
    if (created == true && mounted) {
      _showSnack('Kos baru berhasil ditambahkan');
      await refreshData();
    }
  }

  Future<void> _openEditKos(Kos kos) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => EditKosScreen(kos: kos)),
    );
    if (updated == true && mounted) {
      _showSnack('Data kos berhasil diperbarui');
      await refreshData();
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
    await refreshData();
    if (changed == true && mounted) {
      _showSnack('Data monitoring "${kos.title}" diperbarui');
    }
  }

  Future<void> _confirmAndDeleteKos(Kos kos) async {
    if (_deletingIds.contains(kos.id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Hapus Properti Kos?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: KosKuyColors.ink900,
            letterSpacing: -0.3,
          ),
        ),
        content: Text(
          'Listing "${kos.title}" beserta data terkait akan dihapus permanen.',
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
              'Batal',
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
              'Hapus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingIds.add(kos.id));
    try {
      await ApiService.deleteKos(kos.id);
      if (!mounted) return;
      setState(() {
        _cachedKosList.removeWhere((item) => item.id == kos.id);
      });
      _showSnack('Properti "${kos.title}" berhasil dihapus');
      await refreshData();
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _deletingIds.remove(kos.id));
      }
    }
  }

  List<Kos> _ownedKosList(List<Kos> source, dynamic ownerId) {
    if (ownerId == null) return source;
    final ownerIdStr = ownerId.toString();
    return source
        .where(
          (k) => k.owner?.id != null && k.owner!.id.toString() == ownerIdStr,
        )
        .toList();
  }

  String _formatRupiah(int amount) {
    final str = amount.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return 'Rp $buffer';
  }

  String? _resolveImageUrl(Kos kos) {
    if (kos.images.isEmpty) return null;

    final base = ApiConfig.baseUrl.replaceFirst(RegExp(r'/$'), '');

    for (final img in kos.images) {
      final rawPath = img.imagePath.trim();
      if (rawPath.isNotEmpty) {
        final cleanPath = rawPath
            .replaceFirst(RegExp(r'^/?storage/'), '')
            .replaceFirst(RegExp(r'^/'), '');
        return '$base/storage/$cleanPath';
      }

      final rawUrl = img.url?.trim();
      if (rawUrl != null && rawUrl.isNotEmpty) {
        final parsed = Uri.tryParse(rawUrl);
        final path = parsed != null ? parsed.path : rawUrl;
        final cleanPath = path
            .replaceFirst(RegExp(r'^/?storage/'), '')
            .replaceFirst(RegExp(r'^/'), '');
        return '$base/storage/$cleanPath';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      body: RefreshIndicator(
        color: KosKuyColors.brand600,
        backgroundColor: Colors.white,
        onRefresh: refreshData,
        child: FutureBuilder(
          future: _meFuture,
          builder: (context, meSnap) {
            final me = meSnap.data ?? const <String, dynamic>{};
            final ownerId = me['id'];

            return FutureBuilder<List<Kos>>(
              future: _kosFuture,
              builder: (context, kosSnap) {
                final isInitialWaiting =
                    kosSnap.connectionState == ConnectionState.waiting &&
                        !_hasLoadedOnce;
                final rawList = kosSnap.data ?? _cachedKosList;
                final ownedList = _ownedKosList(rawList, ownerId);

                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildGrandDarkHeader(),
                      Transform.translate(
                        offset: const Offset(0, -34),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (isInitialWaiting)
                                _buildLoading()
                              else if (kosSnap.hasError && !_hasLoadedOnce)
                                _buildError(kosSnap.error!)
                              else if (ownedList.isEmpty)
                                _buildEmptyShowcase()
                              else ...[
                                _buildAddActionCard(ownedList.length),
                                const SizedBox(height: 16),
                                for (int i = 0; i < ownedList.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 16),
                                  _buildGrandKosCard(ownedList[i]),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildGrandDarkHeader() {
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
          bottom: Radius.circular(34),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: -60,
            left: -40,
            child: Container(
              width: 220,
              height: 220,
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
          Positioned(
            bottom: -50,
            right: -30,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF818CF8).withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 34, 24, 62),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: const [
                    Text(
                      'Properti',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -1.0,
                        height: 1.12,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Manajemen unit kos, kamar, dan publikasi listing',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: Color(0xFF9AA2B5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddActionCard(int totalUnits) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$totalUnits Unit Terdaftar',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: KosKuyColors.ink950,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Tambah unit kos baru atau kelola kamar aktif',
                  style: TextStyle(
                    fontSize: 12,
                    color: KosKuyColors.ink500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: _openCreateKos,
            style: ElevatedButton.styleFrom(
              backgroundColor: KosKuyColors.brand600,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              shape: const StadiumBorder(),
            ),
            child: const Text(
              '+ Tambah Kos',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGrandKosCard(Kos kos) {
    final isDeleting = _deletingIds.contains(kos.id);
    final imgUrl = _resolveImageUrl(kos);
    final genderLabel = kos.genderType.trim().isEmpty
        ? 'Kos'
        : kos.genderType[0].toUpperCase() + kos.genderType.substring(1);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                    child: SizedBox(
                      height: 184,
                      width: double.infinity,
                      child: imgUrl != null
                          ? Image.network(
                              imgUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _imageFallback(),
                            )
                          : _imageFallback(),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(26),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.14),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.72),
                          ],
                          stops: const [0.0, 0.42, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    left: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        genderLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: KosKuyColors.ink900,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: kos.isAvailable
                            ? KosKuyColors.accent50
                            : Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        kos.isAvailable ? 'Tersedia' : 'Penuh',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: kos.isAvailable
                              ? KosKuyColors.accent700
                              : KosKuyColors.ink700,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          kos.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 13.5,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                kos.address,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Tarif Sewa Bulanan',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: KosKuyColors.ink500,
                      ),
                    ),
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: _formatRupiah(kos.pricePerMonth),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: KosKuyColors.brand700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const TextSpan(
                            text: ' /bulan',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: KosKuyColors.ink500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 1, color: KosKuyColors.ink100),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 13),
            child: isDeleting
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: KosKuyColors.brand600,
                      ),
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _openMonitoringKos(kos),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: KosKuyColors.brand600,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 10.5),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Monitoring Kamar',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _openEditKos(kos),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: KosKuyColors.ink900,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: KosKuyColors.ink200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10.5,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'Edit',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => _confirmAndDeleteKos(kos),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 39,
                          height: 39,
                          decoration: BoxDecoration(
                            color: _rose50,
                            shape: BoxShape.circle,
                            border: Border.all(color: _rose200),
                          ),
                          child: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: _rose700,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _imageFallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E263D),
            Color(0xFF0F1422),
          ],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.apartment_rounded,
          size: 40,
          color: Colors.white54,
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 64),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: const Center(
        child: CircularProgressIndicator(color: KosKuyColors.brand600),
      ),
    );
  }

  Widget _buildError(Object error) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        children: [
          const Text(
            'Tidak dapat memuat properti',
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
            style: const TextStyle(fontSize: 12.5, color: KosKuyColors.ink500),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: refreshData,
            style: ElevatedButton.styleFrom(
              backgroundColor: KosKuyColors.brand600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyShowcase() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Belum Ada Unit Kos Terdaftar',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink950,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Publikasikan properti kos pertama kamu untuk mengatur ketersediaan kamar, fasilitas, dan menerima pengajuan sewa.',
            style: TextStyle(
              fontSize: 13,
              height: 1.55,
              color: KosKuyColors.ink500,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: KosKuyColors.ink50,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: KosKuyColors.ink100),
            ),
            child: Column(
              children: [
                _stepItem('01', 'Lengkapi profil kos, tarif bulanan & foto unit'),
                const SizedBox(height: 12),
                _stepItem('02', 'Kelola status tiap kamar di Monitoring'),
                const SizedBox(height: 12),
                _stepItem('03', 'Konfirmasi booking masuk dari penyewa'),
              ],
            ),
          ),
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: _openCreateKos,
            style: ElevatedButton.styleFrom(
              backgroundColor: KosKuyColors.brand600,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: const StadiumBorder(),
            ),
            child: const Text(
              '+ Tambah Kos',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepItem(String index, String label) {
    return Row(
      children: [
        Text(
          index,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: KosKuyColors.brand600,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: KosKuyColors.ink700,
            ),
          ),
        ),
      ],
    );
  }
}