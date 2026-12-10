import 'package:flutter/material.dart';

import '../models/thrift.dart';
import '../services/api_service.dart';
import '../widgets/cards/thrift_card.dart';
import 'chat_screen.dart';
import 'thrift_detail_screen.dart';

enum _ThriftSort {
  terbaru('Terbaru'),
  termurah('Termurah'),
  termahal('Termahal'),
  nama('Nama A-Z');

  final String label;
  const _ThriftSort(this.label);
}

class ThriftListScreen extends StatefulWidget {
  final String? initialSearch;
  final String? initialCategoryId;

  const ThriftListScreen({
    super.key,
    this.initialSearch,
    this.initialCategoryId,
  });

  @override
  State<ThriftListScreen> createState() => _ThriftListScreenState();
}

class _ThriftListScreenState extends State<ThriftListScreen> {
  static const Color _ink950 = Color(0xFF0C1019);
  static const Color _ink900 = Color(0xFF171C2B);
  static const Color _ink800 = Color(0xFF262D3F);
  static const Color _ink700 = Color(0xFF3B4358);
  static const Color _ink600 = Color(0xFF515A72);
  static const Color _ink500 = Color(0xFF6F7891);
  static const Color _ink400 = Color(0xFF9AA2B5);
  static const Color _ink300 = Color(0xFFC8CDD9);
  static const Color _ink200 = Color(0xFFE0E3EA);
  static const Color _ink100 = Color(0xFFEEF0F4);
  static const Color _ink50 = Color(0xFFF7F8FA);

  static const Color _brand500 = Color(0xFF6366F1);

  static const Color _accent300 = Color(0xFF6EE7B7);
  static const Color _accent500 = Color(0xFF10B981);
  static const Color _accent600 = Color(0xFF059669);

  // Cache kategori agar tidak hilang/berkedip saat pindah tab
  static List<Category>? _cachedCategories;

  late final TextEditingController _searchController;

  late List<Category> _categories;
  String? _selectedCategory;
  String _searchQuery = '';

  int? _minPrice;
  int? _maxPrice;
  bool _onlyAvailable = false;
  _ThriftSort _sortBy = _ThriftSort.terbaru;

  var _cachedProducts = <ThriftProduct>[];
  bool _hasLoadedOnce = false;
  bool _isFiltering = false;

  Future<List<ThriftProduct>>? _future;

  @override
  void initState() {
    super.initState();
    _searchQuery = (widget.initialSearch ?? '').trim();
    _searchController = TextEditingController(text: _searchQuery);
    _selectedCategory = (widget.initialCategoryId != null &&
            widget.initialCategoryId!.isNotEmpty)
        ? widget.initialCategoryId
        : null;

    _categories = List<Category>.from(_cachedCategories ?? const []);

    _future = _loadThriftData(
      search: _searchQuery.isEmpty ? null : _searchQuery,
      categoryId: _selectedCategory,
    );
    _loadCategories();
  }

  Future<List<ThriftProduct>> _loadThriftData({
    String? search,
    String? categoryId,
  }) async {
    final result = await ApiService.getThriftList(
      search: search,
      categoryId: categoryId,
    );
    if (mounted) {
      _cachedProducts = result;
      _hasLoadedOnce = true;
    }
    return result;
  }

  Future<void> _loadCategories() async {
    try {
      final categories = await ApiService.getCategories();
      if (categories.isNotEmpty) {
        _cachedCategories = categories;
      }
      if (!mounted || categories.isEmpty) return;
      setState(() {
        _categories = categories;
      });
    } catch (_) {
      // Pertahankan kategori yang sudah ada bila gagal memuat ulang.
    }
  }

  int get _activeFilterCount {
    int count = 0;
    if (_searchQuery.isNotEmpty) count++;
    if (_selectedCategory != null) count++;
    if (_minPrice != null) count++;
    if (_maxPrice != null) count++;
    if (_onlyAvailable) count++;
    return count;
  }

  void _dismissKeyboardIfFocused() {
    final currentFocus = FocusManager.instance.primaryFocus;
    if (currentFocus != null && currentFocus.hasFocus) {
      currentFocus.unfocus();
    }
  }

  Future<void> _applySearch() async {
    _dismissKeyboardIfFocused();
    final query = _searchController.text.trim();
    final future = _loadThriftData(
      search: query.isEmpty ? null : query,
      categoryId: _selectedCategory,
    );

    setState(() {
      _searchQuery = query;
      _isFiltering = true;
      _future = future;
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

  Future<void> _selectCategory(String? categoryId) async {
    _dismissKeyboardIfFocused();
    final nextCategory = _selectedCategory == categoryId ? null : categoryId;
    final future = _loadThriftData(
      search: _searchQuery.isEmpty ? null : _searchQuery,
      categoryId: nextCategory,
    );

    setState(() {
      _selectedCategory = nextCategory;
      _isFiltering = true;
      _future = future;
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

  Future<void> _refresh() async {
    final future = _loadThriftData(
      search: _searchQuery.isEmpty ? null : _searchQuery,
      categoryId: _selectedCategory,
    );
    setState(() {
      _future = future;
    });
    await future;
  }

  Future<void> _resetAllFilters() async {
    _dismissKeyboardIfFocused();
    _searchController.clear();
    final future = _loadThriftData();

    setState(() {
      _searchQuery = '';
      _selectedCategory = null;
      _minPrice = null;
      _maxPrice = null;
      _onlyAvailable = false;
      _sortBy = _ThriftSort.terbaru;
      _isFiltering = true;
      _future = future;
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

  bool _matchesSearch(ThriftProduct item, String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return true;

    final sellerName = item.seller?.name.toLowerCase() ?? '';
    final haystack = '${item.title} ${item.description} $sellerName'.toLowerCase();
    final tokens = trimmed.split(' ').where((part) => part.isNotEmpty);

    for (final token in tokens) {
      if (!haystack.contains(token)) {
        return false;
      }
    }
    return true;
  }

  List<ThriftProduct> _filterAndSort(List<ThriftProduct> raw) {
    var list = raw.where((item) {
      if (!_matchesSearch(item, _searchQuery)) return false;
      if (_minPrice != null && item.price < _minPrice!) return false;
      if (_maxPrice != null && item.price > _maxPrice!) return false;
      if (_onlyAvailable && item.isSold) return false;
      return true;
    }).toList();

    switch (_sortBy) {
      case _ThriftSort.terbaru:
        list.sort((a, b) => b.id.compareTo(a.id));
        break;
      case _ThriftSort.termurah:
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case _ThriftSort.termahal:
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case _ThriftSort.nama:
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
    }

    return list;
  }

  void _openDetail(ThriftProduct product) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ThriftDetailScreen(productId: product.id),
      ),
    );
    if (mounted) _refresh();
  }

  void _openSellerChat(ThriftProduct product) {
    if (product.seller != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            kosId: product.id,
            ownerId: product.seller!.id,
            recipientName: product.seller!.name,
          ),
        ),
      );
    } else {
      _openDetail(product);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
            color: _ink400,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                textAlignVertical: TextAlignVertical.center,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value.trim();
                  });
                },
                onSubmitted: (_) => _applySearch(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(
                  hintText: 'Cari buku, kipas, kursi, elektronik…',
                  hintStyle: TextStyle(
                    color: Color(0xFF7B849B),
                    fontSize: 13,
                    height: 1.25,
                    fontWeight: FontWeight.w400,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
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
                _applySearch();
              },
              borderRadius: BorderRadius.circular(999),
              child: const SizedBox(
                width: 30,
                height: 30,
                child: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: _ink400,
                ),
              ),
            ),
          const SizedBox(width: 4),
          SizedBox(
            height: 40,
            child: ElevatedButton(
              onPressed: _applySearch,
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent600,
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

  Widget _buildHeroHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: _ink950,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(32),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _accent500.withValues(alpha: 0.25),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -90,
            left: -60,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _brand500.withValues(alpha: 0.25),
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
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.6,
                      ),
                      children: [
                        TextSpan(text: 'Katalog '),
                        TextSpan(
                          text: 'Thrift\n',
                          style: TextStyle(color: _accent300),
                        ),
                        TextSpan(text: 'Terlengkap'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.55,
                        fontWeight: FontWeight.w400,
                        color: _ink400,
                      ),
                      children: [
                        TextSpan(
                          text: 'Barang ',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        TextSpan(
                          text:
                              'dari mahasiswa dan jubel sekitar. Kondisi ditulis jujur, harga masuk akal, dan ',
                        ),
                        TextSpan(
                          text: 'tanpa komisi',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _accent300,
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
                        _buildHeaderChip(
                          label: 'Semua',
                          isActive: _selectedCategory == null,
                          onTap: () {
                            if (_selectedCategory != null) {
                              _selectCategory(null);
                            }
                          },
                        ),
                        ..._categories.map(
                          (cat) => _buildHeaderChip(
                            label: cat.name,
                            isActive: _selectedCategory == cat.id.toString(),
                            onTap: () => _selectCategory(cat.id.toString()),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderChip({
    required String label,
    required bool isActive,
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
            color: isActive
                ? Colors.white
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isActive
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: isActive ? _ink900 : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(int shownCount, int totalCount) {
    final activeCategoryName = _selectedCategory == null
        ? null
        : _categories
            .where((c) => c.id.toString() == _selectedCategory)
            .map((c) => c.name)
            .firstOrNull;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _showFilterSheet,
                icon: const Icon(
                  Icons.filter_alt_outlined,
                  size: 16,
                  color: _accent600,
                ),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Filter',
                      style: TextStyle(
                        color: _ink900,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_activeFilterCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: _accent600,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$_activeFilterCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: _ink200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const Spacer(),
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _ink200),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<_ThriftSort>(
                    value: _sortBy,
                    dropdownColor: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    elevation: 3,
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: _ink600,
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _ink800,
                    ),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _sortBy = val);
                      }
                    },
                    items: _ThriftSort.values
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.label),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: _ink600,
                          ),
                          children: [
                            const TextSpan(text: 'Menampilkan '),
                            TextSpan(
                              text: '$shownCount',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _ink900,
                              ),
                            ),
                            const TextSpan(text: ' dari '),
                            TextSpan(
                              text: '$totalCount',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _ink900,
                              ),
                            ),
                            const TextSpan(text: ' barang'),
                            if (activeCategoryName != null)
                              TextSpan(
                                text: ' di $activeCategoryName',
                                style: const TextStyle(color: _ink400),
                              ),
                          ],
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
                          color: _accent600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_activeFilterCount > 0)
                GestureDetector(
                  onTap: _resetAllFilters,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: _ink600,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Reset',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _ink600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showFilterSheet() {
    final minCtrl = TextEditingController(
      text: _minPrice != null ? _minPrice.toString() : '',
    );
    final maxCtrl = TextEditingController(
      text: _maxPrice != null ? _maxPrice.toString() : '',
    );
    bool tempAvailable = _onlyAvailable;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.filter_alt_outlined,
                        color: _accent600,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Filter Barang Thrift',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _ink900,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: _ink400),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Rentang harga',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _ink700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: minCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: _ink900,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Min (Rp)',
                            hintStyle: const TextStyle(
                              color: _ink400,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _ink200),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _ink200),
                            ),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text('–', style: TextStyle(color: _ink300)),
                      ),
                      Expanded(
                        child: TextField(
                          controller: maxCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: _ink900,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Maks (Rp)',
                            hintStyle: const TextStyle(
                              color: _ink400,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _ink200),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _ink200),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: () {
                      setModalState(() => tempAvailable = !tempAvailable);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _ink100),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: tempAvailable,
                              activeColor: _accent600,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                              onChanged: (val) {
                                setModalState(
                                  () => tempAvailable = val ?? false,
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Hanya yang belum terjual',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: _ink700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _resetAllFilters();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _ink700,
                            side: const BorderSide(color: _ink200),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Reset',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _minPrice = int.tryParse(minCtrl.text.trim());
                              _maxPrice = int.tryParse(maxCtrl.text.trim());
                              _onlyAvailable = tempAvailable;
                            });
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.filter_alt_outlined, size: 16),
                          label: const Text(
                            'Terapkan',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accent600,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildProductGrid(List<ThriftProduct> products) {
    if (products.isEmpty) {
      return _buildEmptyState();
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 16,
        mainAxisExtent: 292,
      ),
      itemCount: products.length,
      itemBuilder: (context, index) {
        final product = products[index];
        return ThriftCard(
          product: product,
          onTap: () => _openDetail(product),
          onChatTap: () => _openSellerChat(product),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _ink100),
        ),
        child: Column(
          children: [
            const Text(
              'Barang tidak ditemukan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _ink900,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Belum ada barang yang cocok. Coba kata kunci lain atau pilih kategori berbeda.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _ink500,
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: _resetAllFilters,
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent600,
                side: const BorderSide(color: Color(0xFFA7F3D0)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Lihat semua barang',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _ink100),
        ),
        child: Column(
          children: [
            const Text(
              'Gagal Memuat Produk',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _ink900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              error.replaceFirst('Exception: ', ''),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: _ink500,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _refresh,
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent600,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Coba Lagi',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ink50,
      body: FutureBuilder<List<ThriftProduct>>(
        future: _future,
        builder: (context, snapshot) {
          final isInitialWaiting =
              snapshot.connectionState == ConnectionState.waiting &&
                  !_hasLoadedOnce;
          final rawProducts = snapshot.data ?? _cachedProducts;
          final filteredProducts = _filterAndSort(rawProducts);

          return RefreshIndicator(
            color: _accent600,
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _buildHeroHeader(),
                ),
                if (isInitialWaiting)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 72),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: _accent600,
                          strokeWidth: 2.5,
                        ),
                      ),
                    ),
                  )
                else if (snapshot.hasError && !_hasLoadedOnce)
                  SliverToBoxAdapter(
                    child: _buildErrorState(snapshot.error.toString()),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: _buildToolbar(
                      filteredProducts.length,
                      rawProducts.length,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _buildProductGrid(filteredProducts),
                  ),
                ],
                const SliverToBoxAdapter(
                  child: SizedBox(height: 16),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}