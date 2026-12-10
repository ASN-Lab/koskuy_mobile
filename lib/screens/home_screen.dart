import 'package:flutter/material.dart';

import '../main.dart';
import '../models/kos.dart';
import '../models/thrift.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/cards/kos_card.dart';
import '../widgets/cards/thrift_card.dart';
import 'booking_history_screen.dart';
import 'kos_detail_screen.dart';
import 'kos_list_screen.dart';
import 'thrift_detail_screen.dart';
import 'thrift_list_screen.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int>? onSwitchTab;

  const HomeScreen({super.key, this.onSwitchTab});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  static const List<String> _thriftKeywords = [
    'elektronik',
    'meja',
    'kursi',
    'kipas',
    'lemari',
    'buku',
    'kasur',
    'galon',
    'dispenser',
    'kompor',
    'thrift',
  ];

  static const List<String> _kosKeywords = [
    'kos',
    'kost',
    'putra',
    'putri',
    'campur',
    'kamar',
  ];

  late Future<List<Kos>> _kosFuture;
  late Future<List<ThriftProduct>> _thriftFuture;

  int _searchTab = 0; // 0 = Kos, 1 = Thrift
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _loadData() {
    _kosFuture = ApiService.getKosList();
    _thriftFuture = ApiService.getThriftList();
  }

  Future<void> refreshData() async {
    setState(() {
      _loadData();
    });
    await Future.wait([
      _kosFuture.then<void>((_) {}, onError: (_) {}),
      _thriftFuture.then<void>((_) {}, onError: (_) {}),
    ]);
  }

  void _goToKosTab() {
    if (widget.onSwitchTab != null) {
      widget.onSwitchTab!(1);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const MainScreen(initialIndex: 1),
        ),
      );
    }
  }

  void _goToThriftTab() {
    if (widget.onSwitchTab != null) {
      widget.onSwitchTab!(2);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const MainScreen(initialIndex: 2),
        ),
      );
    }
  }

  void _handleSearch({
    String? genderOverride,
    String? maxPriceOverride,
    String? queryOverride,
  }) {
    final query = (queryOverride ?? _searchCtrl.text).trim();
    final lower = query.toLowerCase();
    FocusManager.instance.primaryFocus?.unfocus();

    bool goToThrift = _searchTab == 1;

    if (genderOverride != null || maxPriceOverride != null) {
      goToThrift = false;
    } else if (lower.isNotEmpty) {
      final hasThriftKw = _thriftKeywords.any((kw) => lower.contains(kw));
      final hasKosKw = _kosKeywords.any((kw) => lower.contains(kw));

      if (_searchTab == 0 && hasThriftKw && !hasKosKw) {
        goToThrift = true;
      } else if (_searchTab == 1 && hasKosKw && !hasThriftKw) {
        goToThrift = false;
      }
    }

    if (!goToThrift) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => KosListScreen(
            initialSearch: query,
            initialGenderType: genderOverride,
            initialMaxPrice: maxPriceOverride,
          ),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ThriftListScreen(initialSearch: query),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      body: RefreshIndicator(
        onRefresh: refreshData,
        color: KosKuyColors.brand600,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopSection(),
              const SizedBox(height: 24),
              _buildRecommendedKos(),
              const SizedBox(height: 24),
              _buildRecommendedThrift(),
              const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. TOP SECTION (App Bar ber-logo + Pembatas + Search)
  // ===========================================================================
  Widget _buildTopSection() {
    return Stack(
      children: [
        Positioned.fill(
          bottom: 78,
          child: Container(
            decoration: const BoxDecoration(
              gradient: KosKuyColors.inkGradient,
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(32),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    _headerIconButton(
                      icon: Icons.receipt_long_outlined,
                      tooltip: 'Riwayat Pesanan',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const BookingHistoryScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    _headerIconButton(
                      icon: Icons.notifications_none,
                      tooltip: 'Notifikasi',
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/notifications',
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
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: _buildSearchCard(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _headerIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
            ),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }

  Widget _buildCapsuleSearchInput({
    required bool isKos,
    required Color buttonColor,
  }) {
    final hasText = _searchCtrl.text.isNotEmpty;

    return Container(
      height: 52,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: BoxDecoration(
        color: KosKuyColors.ink50,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: KosKuyColors.ink200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.search_rounded,
            size: 20,
            color: KosKuyColors.ink400,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                textAlignVertical: TextAlignVertical.center,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _handleSearch(),
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                  color: KosKuyColors.ink800,
                ),
                decoration: InputDecoration(
                  hintText: isKos
                      ? 'Cari daerah, alamat, atau nama kos…'
                      : 'Cari buku, kipas, kursi, elektronik…',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    height: 1.25,
                    color: KosKuyColors.ink400,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                ),
              ),
            ),
          ),
          if (hasText)
            InkWell(
              onTap: () {
                _searchCtrl.clear();
                setState(() {});
              },
              borderRadius: BorderRadius.circular(999),
              child: const SizedBox(
                width: 30,
                height: 30,
                child: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: KosKuyColors.ink400,
                ),
              ),
            ),
          const SizedBox(width: 4),
          SizedBox(
            height: 40,
            child: ElevatedButton(
              onPressed: () => _handleSearch(),
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Cari',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchCard() {
    final isKos = _searchTab == 0;
    final buttonColor =
        isKos ? KosKuyColors.brand600 : KosKuyColors.accent600;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: KosKuyColors.ink100,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                _tabPill(
                  label: 'Cari Kos',
                  active: isKos,
                  activeColor: KosKuyColors.brand700,
                  onTap: () => setState(() {
                    _searchTab = 0;
                    _searchCtrl.clear();
                  }),
                ),
                _tabPill(
                  label: 'Cari Thrift',
                  active: !isKos,
                  activeColor: KosKuyColors.accent700,
                  onTap: () => setState(() {
                    _searchTab = 1;
                    _searchCtrl.clear();
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _buildCapsuleSearchInput(isKos: isKos, buttonColor: buttonColor),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: isKos
                  ? [
                      _quickChip(
                        'Magelang',
                        onTap: () {
                          _searchCtrl.text = 'Magelang';
                          setState(() {});
                          _handleSearch(queryOverride: 'Magelang');
                        },
                      ),
                      _quickChip(
                        'Kos Putra',
                        onTap: () => _handleSearch(genderOverride: 'putra'),
                      ),
                      _quickChip(
                        'Kos Putri',
                        onTap: () => _handleSearch(genderOverride: 'putri'),
                      ),
                      _quickChip(
                        'Campur',
                        onTap: () => _handleSearch(genderOverride: 'campur'),
                      ),
                      _quickChip(
                        '< Rp 1 Juta',
                        onTap: () =>
                            _handleSearch(maxPriceOverride: '1000000'),
                      ),
                    ]
                  : [
                      _quickChip(
                        'Semua Barang',
                        onTap: _goToThriftTab,
                      ),
                      _quickChip(
                        'Elektronik',
                        onTap: () {
                          _searchCtrl.text = 'Elektronik';
                          setState(() {});
                          _handleSearch(queryOverride: 'Elektronik');
                        },
                      ),
                      _quickChip(
                        'Furnitur',
                        onTap: () {
                          _searchCtrl.text = 'Meja';
                          setState(() {});
                          _handleSearch(queryOverride: 'Meja');
                        },
                      ),
                      _quickChip(
                        'Buku Kuliah',
                        onTap: () {
                          _searchCtrl.text = 'Buku';
                          setState(() {});
                          _handleSearch(queryOverride: 'Buku');
                        },
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabPill({
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: const Color(0xFF101828).withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: active ? activeColor : KosKuyColors.ink500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickChip(String label, {required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: KosKuyColors.ink50,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: KosKuyColors.ink200),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: KosKuyColors.ink700,
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. KOS TERBARU
  // ===========================================================================
  Widget _buildRecommendedKos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kos Terbaru',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: KosKuyColors.ink900,
                      letterSpacing: -0.4,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Pilihan kamar siap huni di sekitar kampus',
                    style: TextStyle(
                      fontSize: 12,
                      color: KosKuyColors.ink500,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: _goToKosTab,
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
        const SizedBox(height: 10),
        FutureBuilder<List<Kos>>(
          future: _kosFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 200,
                child: Center(
                  child: CircularProgressIndicator(
                    color: KosKuyColors.brand600,
                  ),
                ),
              );
            }
            final list = snapshot.data ?? [];
            if (list.isEmpty) {
              return _emptyBox('Belum ada kos tersedia saat ini.');
            }
            final items = list.take(5).toList();
            return SingleChildScrollView(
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
                        child: GestureDetector(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    KosDetailScreen(kosId: items[i].id),
                              ),
                            );
                            if (mounted) {
                              refreshData();
                            }
                          },
                          child: KosCard(kos: items[i]),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // ===========================================================================
  // 3. THRIFT PILIHAN
  // ===========================================================================
  Widget _buildRecommendedThrift() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Thrift Pilihan',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: KosKuyColors.ink900,
                      letterSpacing: -0.4,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Barang bekas layak pakai dari mahasiswa lain',
                    style: TextStyle(
                      fontSize: 12,
                      color: KosKuyColors.ink500,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: _goToThriftTab,
                child: const Text(
                  'Lihat katalog',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: KosKuyColors.accent600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        FutureBuilder<List<ThriftProduct>>(
          future: _thriftFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 200,
                child: Center(
                  child: CircularProgressIndicator(
                    color: KosKuyColors.accent600,
                  ),
                ),
              );
            }
            final list = snapshot.data ?? [];
            if (list.isEmpty) {
              return _emptyBox('Belum ada barang thrift tersedia saat ini.');
            }
            final items = list.take(5).toList();
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(width: 14),
                      SizedBox(
                        width: 248,
                        child: GestureDetector(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ThriftDetailScreen(productId: items[i].id),
                              ),
                            );
                            if (mounted) {
                              refreshData();
                            }
                          },
                          child: ThriftCard(product: items[i]),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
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