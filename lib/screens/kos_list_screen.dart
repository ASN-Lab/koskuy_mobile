import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/kos.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/cards/kos_card.dart';
import 'kos_detail_screen.dart';

class KosListScreen extends StatefulWidget {
  final String? initialSearch;
  final String? initialGenderType;
  final String? initialMaxPrice;

  const KosListScreen({
    super.key,
    this.initialSearch,
    this.initialGenderType,
    this.initialMaxPrice,
  });

  @override
  State<KosListScreen> createState() => _KosListScreenState();
}

class _KosListScreenState extends State<KosListScreen> {
  // Koordinat referensi default area Magelang jika lokasi perangkat belum diaktifkan.
  static const double _fallbackLat = -7.4706;
  static const double _fallbackLng = 110.2178;

  late final TextEditingController _searchController;
  final TextEditingController _minPriceController = TextEditingController();
  late final TextEditingController _maxPriceController;

  String? _genderType;
  String _searchQuery = '';
  String _sortBy =
      'latest'; // 'latest' | 'nearest' | 'price_asc' | 'price_desc' | 'name_asc'
  late Future<List<Kos>> _future;

  var _cachedKosList = <Kos>[];
  bool _hasLoadedOnce = false;
  bool _showFilter = false;
  bool _isFiltering = false;

  @override
  void initState() {
    super.initState();
    _searchQuery = (widget.initialSearch ?? '').trim();
    _searchController = TextEditingController(text: _searchQuery);
    _maxPriceController = TextEditingController(
      text: widget.initialMaxPrice ?? '',
    );
    _genderType = (widget.initialGenderType != null &&
            widget.initialGenderType!.isNotEmpty)
        ? widget.initialGenderType
        : null;

    _future = _loadData(
      genderType: _genderType,
      maxPrice: _maxPriceController.text.trim().isEmpty
          ? null
          : _maxPriceController.text.trim(),
    );
  }

  Future<List<Kos>> _loadData({
    String? genderType,
    String? minPrice,
    String? maxPrice,
  }) async {
    final result = await ApiService.getKosList(
      genderType: genderType,
      minPrice: minPrice,
      maxPrice: maxPrice,
    );
    if (mounted) {
      _cachedKosList = result;
      _hasLoadedOnce = true;
    }
    return result;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _minPriceController.dispose();
    _maxPriceController.dispose();
    super.dispose();
  }

  int get _activeFilterCount {
    int count = 0;
    if (_searchQuery.isNotEmpty) count++;
    if (_genderType != null) count++;
    if (_minPriceController.text.trim().isNotEmpty) count++;
    if (_maxPriceController.text.trim().isNotEmpty) count++;
    return count;
  }

  bool _matchesAreaOrQuery(Kos kos, String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return true;

    final combinedText =
        '${kos.address} ${kos.title} ${kos.description}'.toLowerCase();
    final tokens =
        trimmed.split(' ').where((part) => part.isNotEmpty).toList();

    for (final token in tokens) {
      if (!combinedText.contains(token)) {
        return false;
      }
    }
    return true;
  }

  double? _toDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString().trim());
  }

  double _distanceKm(Kos kos, double fromLat, double fromLng) {
    final kosLat = _toDouble(kos.latitude);
    final kosLng = _toDouble(kos.longitude);

    if (kosLat == null || kosLng == null) {
      return double.infinity;
    }

    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(kosLat - fromLat);
    final dLng = _degToRad(kosLng - fromLng);
    final lat1 = _degToRad(fromLat);
    final lat2 = _degToRad(kosLat);

    final sinLat = math.sin(dLat / 2);
    final sinLng = math.sin(dLng / 2);
    final a =
        (sinLat * sinLat) + (sinLng * sinLng) * math.cos(lat1) * math.cos(lat2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degToRad(double deg) => deg * (math.pi / 180.0);

  List<Kos> _filterAndSort(List<Kos> source) {
    final minVal = int.tryParse(_minPriceController.text.trim());
    final maxVal = int.tryParse(_maxPriceController.text.trim());

    final filtered = source.where((kos) {
      if (!_matchesAreaOrQuery(kos, _searchQuery)) return false;

      if (_genderType != null && _genderType!.isNotEmpty) {
        final itemGender = kos.genderType.trim().toLowerCase();
        if (itemGender.isNotEmpty && itemGender != _genderType!.toLowerCase()) {
          return false;
        }
      }

      if (minVal != null && kos.pricePerMonth < minVal) return false;
      if (maxVal != null && kos.pricePerMonth > maxVal) return false;

      return true;
    }).toList();

    switch (_sortBy) {
      case 'nearest':
        filtered.sort((a, b) {
          final distA = _distanceKm(a, _fallbackLat, _fallbackLng);
          final distB = _distanceKm(b, _fallbackLat, _fallbackLng);
          return distA.compareTo(distB);
        });
        break;
      case 'price_asc':
        filtered.sort((a, b) => a.pricePerMonth.compareTo(b.pricePerMonth));
        break;
      case 'price_desc':
        filtered.sort((a, b) => b.pricePerMonth.compareTo(a.pricePerMonth));
        break;
      case 'name_asc':
        filtered.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      case 'latest':
      default:
        break;
    }

    return filtered;
  }

  void _dismissKeyboardIfFocused() {
    final currentFocus = FocusManager.instance.primaryFocus;
    if (currentFocus != null && currentFocus.hasFocus) {
      currentFocus.unfocus();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value.trim();
    });
  }

  Future<void> _applyFilter() async {
    _dismissKeyboardIfFocused();

    final minPrice = _minPriceController.text.trim();
    final maxPrice = _maxPriceController.text.trim();

    if (minPrice.isNotEmpty && int.tryParse(minPrice) == null) {
      _showMessage('Harga minimum harus berupa angka.');
      return;
    }

    if (maxPrice.isNotEmpty && int.tryParse(maxPrice) == null) {
      _showMessage('Harga maksimum harus berupa angka.');
      return;
    }

    if (minPrice.isNotEmpty &&
        maxPrice.isNotEmpty &&
        int.parse(minPrice) > int.parse(maxPrice)) {
      _showMessage('Harga minimum tidak boleh melebihi harga maksimum.');
      return;
    }

    final future = _loadData(
      genderType: _genderType,
      minPrice: minPrice.isEmpty ? null : minPrice,
      maxPrice: maxPrice.isEmpty ? null : maxPrice,
    );

    setState(() {
      _searchQuery = _searchController.text.trim();
      _isFiltering = true;
      _future = future;
      _showFilter = false;
    });

    try {
      await future;
    } catch (_) {
      // Ditangani oleh FutureBuilder.
    } finally {
      if (mounted) {
        setState(() => _isFiltering = false);
      }
    }
  }

  void _resetFilter() {
    _dismissKeyboardIfFocused();
    _searchController.clear();
    _minPriceController.clear();
    _maxPriceController.clear();

    final future = _loadData();

    setState(() {
      _searchQuery = '';
      _genderType = null;
      _sortBy = 'latest';
      _isFiltering = true;
      _showFilter = false;
      _future = future;
    });

    future.whenComplete(() {
      if (mounted) {
        setState(() => _isFiltering = false);
      }
    });
  }

  Future<void> _refresh() async {
    final minPrice = _minPriceController.text.trim();
    final maxPrice = _maxPriceController.text.trim();

    final future = _loadData(
      genderType: _genderType,
      minPrice: minPrice.isEmpty ? null : minPrice,
      maxPrice: maxPrice.isEmpty ? null : maxPrice,
    );

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Ditangani oleh FutureBuilder.
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: KosKuyColors.ink900,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  void _openDetail(Kos kos) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => KosDetailScreen(kosId: kos.id),
      ),
    );
  }

  Widget _buildSearchBar() {
    final hasQuery = _searchController.text.isNotEmpty;

    return Container(
      height: 52,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.search_rounded,
            size: 20,
            color: Color(0xFF9AA2B5),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                textAlignVertical: TextAlignVertical.center,
                onChanged: _onSearchChanged,
                onSubmitted: (_) => _applyFilter(),
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.25,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(
                  hintText: 'Cari daerah, alamat, atau nama kos…',
                  hintStyle: TextStyle(
                    fontSize: 13,
                    height: 1.25,
                    color: Color(0xFF7B849B),
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
          if (hasQuery)
            InkWell(
              onTap: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
              borderRadius: BorderRadius.circular(999),
              child: const SizedBox(
                width: 30,
                height: 30,
                child: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: Color(0xFF9AA2B5),
                ),
              ),
            ),
          const SizedBox(width: 4),
          SizedBox(
            height: 40,
            child: ElevatedButton(
              onPressed: _applyFilter,
              style: ElevatedButton.styleFrom(
                backgroundColor: KosKuyColors.brand500,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Cari',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDarkHero() {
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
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
                        TextSpan(text: 'Katalog '),
                        TextSpan(
                          text: 'Kos',
                          style: TextStyle(
                            color: Color(0xFF818CF8),
                          ),
                        ),
                        TextSpan(text: '\nTerlengkap'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.55,
                        color: Color(0xFF9AA2B5),
                      ),
                      children: [
                        TextSpan(
                          text: 'Hunian ',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text:
                              'siap huni di sekitar kampus. Fasilitas transparan, harga jelas, dan ',
                        ),
                        TextSpan(
                          text: 'tanpa komisi',
                          style: TextStyle(
                            color: Color(0xFF818CF8),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(text: '.'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _buildSearchBar(),
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _darkFilterPill(
                          label: 'Semua',
                          active: _genderType == null &&
                              _searchQuery.isEmpty &&
                              _maxPriceController.text.trim().isEmpty &&
                              _minPriceController.text.trim().isEmpty,
                          onTap: () {
                            _searchController.clear();
                            _minPriceController.clear();
                            _maxPriceController.clear();
                            setState(() {
                              _searchQuery = '';
                              _genderType = null;
                            });
                          },
                        ),
                        _darkFilterPill(
                          label: 'Magelang',
                          active: _searchQuery.toLowerCase() == 'magelang',
                          onTap: () {
                            final next = _searchQuery.toLowerCase() == 'magelang'
                                ? ''
                                : 'Magelang';
                            _searchController.text = next;
                            setState(() => _searchQuery = next);
                          },
                        ),
                        _darkFilterPill(
                          label: 'Putra',
                          active: _genderType == 'putra',
                          onTap: () {
                            setState(() {
                              _genderType =
                                  _genderType == 'putra' ? null : 'putra';
                            });
                          },
                        ),
                        _darkFilterPill(
                          label: 'Putri',
                          active: _genderType == 'putri',
                          onTap: () {
                            setState(() {
                              _genderType =
                                  _genderType == 'putri' ? null : 'putri';
                            });
                          },
                        ),
                        _darkFilterPill(
                          label: 'Campur',
                          active: _genderType == 'campur',
                          onTap: () {
                            setState(() {
                              _genderType =
                                  _genderType == 'campur' ? null : 'campur';
                            });
                          },
                        ),
                        _darkFilterPill(
                          label: '< Rp 1 Juta',
                          active:
                              _maxPriceController.text.trim() == '1000000' &&
                                  _minPriceController.text.trim().isEmpty,
                          onTap: () {
                            final isCurrentlyActive =
                                _maxPriceController.text.trim() == '1000000' &&
                                    _minPriceController.text.trim().isEmpty;
                            setState(() {
                              if (isCurrentlyActive) {
                                _maxPriceController.clear();
                              } else {
                                _minPriceController.clear();
                                _maxPriceController.text = '1000000';
                              }
                            });
                          },
                        ),
                        _darkFilterPill(
                          label: 'Filter Harga',
                          active: _showFilter,
                          onTap: () {
                            _dismissKeyboardIfFocused();
                            setState(() => _showFilter = !_showFilter);
                          },
                        ),
                      ],
                    ),
                  ),
                  AnimatedCrossFade(
                    firstChild: Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: _buildDarkPricePanel(),
                    ),
                    secondChild: const SizedBox(width: double.infinity),
                    crossFadeState: _showFilter
                        ? CrossFadeState.showFirst
                        : CrossFadeState.showSecond,
                    duration: const Duration(milliseconds: 200),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _darkFilterPill({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: active ? KosKuyColors.ink900 : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _darkInputDecoration({
    required String label,
    required String hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.07),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      labelStyle: const TextStyle(color: Color(0xFF9AA2B5), fontSize: 12),
      hintStyle: const TextStyle(color: Color(0xFF646D82), fontSize: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF818CF8), width: 1.5),
      ),
    );
  }

  Widget _buildDarkPricePanel() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Rentang Harga / Bulan',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_activeFilterCount > 0)
                GestureDetector(
                  onTap: _resetFilter,
                  child: const Text(
                    'Reset semua',
                    style: TextStyle(
                      color: Color(0xFF818CF8),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minPriceController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  decoration: _darkInputDecoration(
                    label: 'Minimum (Rp)',
                    hint: '300000',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _maxPriceController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  decoration: _darkInputDecoration(
                    label: 'Maksimum (Rp)',
                    hint: '1500000',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 42,
            child: ElevatedButton(
              onPressed: _isFiltering ? null : _applyFilter,
              style: ElevatedButton.styleFrom(
                backgroundColor: KosKuyColors.brand500,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: Text(
                _isFiltering ? 'Memproses...' : 'Terapkan Filter',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultBar(int total) {
    final areaLabel = _searchQuery.isEmpty ? '' : ' di "$_searchQuery"';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'Menampilkan $total kos$areaLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: KosKuyColors.ink800,
                    ),
                  ),
                ),
                if (_isFiltering) ...[
                  const SizedBox(width: 8),
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: KosKuyColors.brand600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: KosKuyColors.ink200),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _sortBy,
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(14),
                elevation: 3,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: KosKuyColors.ink600,
                ),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: KosKuyColors.ink800,
                ),
                items: const [
                  DropdownMenuItem(value: 'latest', child: Text('Terbaru')),
                  DropdownMenuItem(value: 'nearest', child: Text('Terdekat')),
                  DropdownMenuItem(value: 'price_asc', child: Text('Termurah')),
                  DropdownMenuItem(
                    value: 'price_desc',
                    child: Text('Termahal'),
                  ),
                  DropdownMenuItem(
                    value: 'name_asc',
                    child: Text('Nama A-Z'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _sortBy = val);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 72),
      child: Center(
        child: CircularProgressIndicator(
          color: KosKuyColors.brand600,
        ),
      ),
    );
  }

  Widget _buildError(Object error) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: KosKuyColors.ink100),
        ),
        child: Column(
          children: [
            const Text(
              'Tidak dapat memuat daftar kos',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: KosKuyColors.ink900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              error.toString().replaceFirst('Exception: ', ''),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: KosKuyColors.ink500,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _refresh,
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
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: KosKuyColors.ink100),
        ),
        child: Column(
          children: [
            const Text(
              'Belum ada kos ditemukan',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: KosKuyColors.ink900,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Coba ubah kata kunci daerah/alamat atau reset filter harga & tipe kos.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: KosKuyColors.ink500,
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: _resetFilter,
              style: OutlinedButton.styleFrom(
                foregroundColor: KosKuyColors.brand600,
                side: const BorderSide(color: KosKuyColors.brand200),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
              ),
              child: const Text(
                'Reset Pencarian',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKosCards(List<Kos> kosList) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1000 ? 3 : 2;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 16,
            mainAxisExtent: 292,
          ),
          itemCount: kosList.length,
          itemBuilder: (context, index) {
            final kos = kosList[index];
            return GestureDetector(
              onTap: () => _openDetail(kos),
              child: KosCard(kos: kos),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      body: RefreshIndicator(
        color: KosKuyColors.brand600,
        backgroundColor: Colors.white,
        onRefresh: _refresh,
        child: FutureBuilder<List<Kos>>(
          future: _future,
          builder: (context, snapshot) {
            final isInitialWaiting =
                snapshot.connectionState == ConnectionState.waiting &&
                    !_hasLoadedOnce;
            final rawList = snapshot.data ?? _cachedKosList;
            final kosList = _filterAndSort(rawList);

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDarkHero(),
                  if (isInitialWaiting)
                    _buildLoading()
                  else if (snapshot.hasError && !_hasLoadedOnce)
                    _buildError(snapshot.error!)
                  else if (kosList.isEmpty)
                    _buildEmpty()
                  else ...[
                    _buildResultBar(kosList.length),
                    _buildKosCards(kosList),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}