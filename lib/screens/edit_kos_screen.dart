import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../models/kos.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class EditKosScreen extends StatefulWidget {
  final Kos kos;

  const EditKosScreen({super.key, required this.kos});

  @override
  State<EditKosScreen> createState() => _EditKosScreenState();
}

class _EditKosScreenState extends State<EditKosScreen> {
  static const Color _rose50 = Color(0xFFFFF1F2);
  static const Color _rose200 = Color(0xFFFECDD3);
  static const Color _rose700 = Color(0xFFBE123C);

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _addressController;
  late final TextEditingController _priceController;
  late final TextEditingController _descriptionController;
  final _customFacilityController = TextEditingController();

  late String _genderType;
  late bool _isAvailable;
  bool _isSubmitting = false;

  final List<String> _presetFacilities = const [
    'WiFi',
    'AC',
    'Kamar Mandi Dalam',
    'Kasur & Lemari',
    'Parkir Motor',
    'Parkir Mobil',
    'Dapur Bersama',
    'CCTV 24 Jam',
    'Laundry',
    'Listrik Termasuk',
  ];

  final Set<String> _selectedFacilities = <String>{};
  final List<({XFile file, Uint8List bytes})> _pickedImages = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.kos.title);
    _addressController = TextEditingController(text: widget.kos.address);
    _priceController =
        TextEditingController(text: widget.kos.pricePerMonth.toString());

    final g = widget.kos.genderType.trim().toLowerCase();
    _genderType = ['putra', 'putri', 'campur'].contains(g) ? g : 'campur';
    _isAvailable = widget.kos.isAvailable;

    _parseInitialDescriptionAndFacilities();
  }

  void _parseInitialDescriptionAndFacilities() {
    for (final f in widget.kos.facilities) {
      final name = f.facilityName.trim();
      if (name.isNotEmpty) {
        _selectedFacilities.add(name);
      }
    }

    final rawDesc = widget.kos.description.trim();
    final match = RegExp(
      r'(?:\r?\n){1,2}Fasilitas:\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(rawDesc);

    if (match != null) {
      final cleanDesc = rawDesc.substring(0, match.start).trim();
      final items = (match.group(1) ?? '')
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty);
      _selectedFacilities.addAll(items);
      _descriptionController = TextEditingController(text: cleanDesc);
    } else {
      _descriptionController = TextEditingController(text: rawDesc);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _addressController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    _customFacilityController.dispose();
    super.dispose();
  }

  String _formatRupiahPreview(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 'Rp 0 /bulan';
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return 'Rp $buffer /bulan';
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

  String? _resolveImageUrl(KosImage img) {
    final base = ApiConfig.baseUrl.replaceFirst(RegExp(r'/$'), '');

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

    return null;
  }

  void _addCustomFacility() {
    final text = _customFacilityController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _selectedFacilities.add(text);
      _customFacilityController.clear();
    });
  }

  Future<void> _pickImages() async {
    if (_isSubmitting) return;
    try {
      final files = await _picker.pickMultiImage(imageQuality: 85);
      if (files.isEmpty || !mounted) return;

      final remaining = 6 - _pickedImages.length;
      if (remaining <= 0) return;

      final loaded = <({XFile file, Uint8List bytes})>[];
      for (final file in files.take(remaining)) {
        final bytes = await file.readAsBytes();
        loaded.add((file: file, bytes: bytes));
      }

      if (!mounted) return;
      setState(() {
        _pickedImages.addAll(loaded);
      });
    } catch (e) {
      _showSnack('Gagal memilih foto: $e', isError: true);
    }
  }

  String _composeDescription() {
    final base = _descriptionController.text.trim();
    if (_selectedFacilities.isEmpty) return base;
    final facilityLine = 'Fasilitas: ${_selectedFacilities.join(', ')}';
    return '$base\n\n$facilityLine';
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      _showSnack('Periksa kembali data yang wajib diisi', isError: true);
      return;
    }

    final cleanPrice =
        int.tryParse(_priceController.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
            0;
    if (cleanPrice <= 0) {
      _showSnack('Harga sewa per bulan harus lebih dari 0', isError: true);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ApiService.updateKos(
        id: widget.kos.id,
        title: _titleController.text.trim(),
        description: _composeDescription(),
        pricePerMonth: cleanPrice,
        genderType: _genderType,
        address: _addressController.text.trim(),
        isAvailable: _isAvailable,
        latitude: widget.kos.latitude,
        longitude: widget.kos.longitude,
        images: _pickedImages.map((e) => e.file).toList(),
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    if (_isSubmitting) return;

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
          'Listing "${widget.kos.title}" beserta data terkait akan dihapus permanen. Lanjutkan?',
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
            style: ElevatedButton.styleFrom(
              backgroundColor: _rose700,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await ApiService.deleteKos(widget.kos.id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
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
                            _buildIdentityCard(),
                            const SizedBox(height: 16),
                            _buildLocationPriceCard(),
                            const SizedBox(height: 16),
                            _buildFacilitiesCard(),
                            const SizedBox(height: 16),
                            _buildPhotosCard(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _buildBottomActionBar(),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. GRAND CENTERED DARK HEADER
  // ===========================================================================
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
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 62),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        InkWell(
                          onTap: _isSubmitting
                              ? null
                              : () => Navigator.pop(context),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.09),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: _isSubmitting ? null : _confirmDelete,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: _rose50.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: _rose200.withValues(alpha: 0.35),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.delete_outline_rounded,
                                  size: 16,
                                  color: Color(0xFFFDA4AF),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Hapus Unit',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFFDA4AF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Edit Data Kos',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.9,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.kos.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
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

  // ===========================================================================
  // 2. KARTU IDENTITAS & TIPE UNIT
  // ===========================================================================
  Widget _buildIdentityCard() {
    return _sectionCard(
      title: 'Informasi Utama',
      subtitle: 'Nama unit kos, tipe penghuni, dan deskripsi singkat',
      children: [
        _fieldLabel('Nama Properti Kos'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _titleController,
          enabled: !_isSubmitting,
          textCapitalization: TextCapitalization.words,
          decoration: _inputDecoration(
            hint: 'Contoh: Kos Harmoni Eksklusif',
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Nama kos wajib diisi';
            }
            if (v.trim().length < 4) {
              return 'Nama kos minimal 4 karakter';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        _fieldLabel('Tipe Penghuni'),
        const SizedBox(height: 8),
        Row(
          children: [
            _genderOption('putra', 'Putra', Icons.male_rounded),
            const SizedBox(width: 8),
            _genderOption('putri', 'Putri', Icons.female_rounded),
            const SizedBox(width: 8),
            _genderOption('campur', 'Campur', Icons.people_outline_rounded),
          ],
        ),
        const SizedBox(height: 16),
        _fieldLabel('Deskripsi Kos'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _descriptionController,
          enabled: !_isSubmitting,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: _inputDecoration(
            hint:
                'Ceritakan keunggulan lokasi, akses kampus/kantor, jam malam, atau peraturan kos...',
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Deskripsi kos wajib diisi';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _genderOption(String value, String label, IconData icon) {
    final selected = _genderType == value;
    return Expanded(
      child: InkWell(
        onTap: _isSubmitting ? null : () => setState(() => _genderType = value),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? KosKuyColors.brand50 : KosKuyColors.ink50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? KosKuyColors.brand600 : KosKuyColors.ink200,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? KosKuyColors.brand600 : KosKuyColors.ink500,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color:
                      selected ? KosKuyColors.brand700 : KosKuyColors.ink700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. KARTU LOKASI, TARIF & STATUS KETERSEDIAAN
  // ===========================================================================
  Widget _buildLocationPriceCard() {
    return _sectionCard(
      title: 'Lokasi & Tarif Sewa',
      subtitle: 'Alamat lengkap properti dan harga sewa per bulan',
      children: [
        _fieldLabel('Alamat Lengkap'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _addressController,
          enabled: !_isSubmitting,
          maxLines: 2,
          textCapitalization: TextCapitalization.sentences,
          decoration: _inputDecoration(
            hint: 'Jl. Kapten Suparman No. 14, Magelang',
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Alamat lengkap wajib diisi';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        _fieldLabel('Harga Sewa per Bulan (Rp)'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _priceController,
          enabled: !_isSubmitting,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          decoration: _inputDecoration(
            hint: 'Contoh: 850000',
          ),
          validator: (v) {
            final numVal =
                int.tryParse((v ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            if (numVal <= 0) {
              return 'Masukkan tarif sewa yang valid';
            }
            return null;
          },
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: KosKuyColors.brand50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: KosKuyColors.brand100),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Tampilan Tarif ke Penyewa',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: KosKuyColors.brand700,
                ),
              ),
              Text(
                _formatRupiahPreview(_priceController.text),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: KosKuyColors.brand700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: KosKuyColors.ink50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: KosKuyColors.ink100),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Status Ketersediaan Kamar',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: KosKuyColors.ink900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isAvailable
                          ? 'Unit aktif & dapat diajukan sewa'
                          : 'Ditandai penuh sementara',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: KosKuyColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _isAvailable,
                activeTrackColor: KosKuyColors.brand600,
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _isAvailable = val),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 4. KARTU FASILITAS
  // ===========================================================================
  Widget _buildFacilitiesCard() {
    final allFacilities = <String>{
      ..._presetFacilities,
      ..._selectedFacilities,
    }.toList();

    return _sectionCard(
      title: 'Fasilitas Kos',
      subtitle: 'Pilih fasilitas yang tersedia untuk menarik calon penyewa',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: allFacilities.map((facility) {
            final active = _selectedFacilities.contains(facility);
            return InkWell(
              onTap: _isSubmitting
                  ? null
                  : () {
                      setState(() {
                        if (active) {
                          _selectedFacilities.remove(facility);
                        } else {
                          _selectedFacilities.add(facility);
                        }
                      });
                    },
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: active ? KosKuyColors.brand600 : KosKuyColors.ink50,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color:
                        active ? KosKuyColors.brand600 : KosKuyColors.ink200,
                  ),
                ),
                child: Text(
                  facility,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : KosKuyColors.ink700,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customFacilityController,
                enabled: !_isSubmitting,
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => _addCustomFacility(),
                decoration: _inputDecoration(
                  hint: 'Tambah fasilitas lainnya...',
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _addCustomFacility,
              style: ElevatedButton.styleFrom(
                backgroundColor: KosKuyColors.ink900,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Tambah',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ===========================================================================
  // 5. KARTU FOTO PROPERTI
  // ===========================================================================
  Widget _buildPhotosCard() {
    final existingUrls = widget.kos.images
        .map(_resolveImageUrl)
        .whereType<String>()
        .toList();

    return _sectionCard(
      title: 'Foto Properti',
      subtitle: 'Unggah hingga 6 foto baru untuk mengganti/menambah tampilan unit',
      children: [
        if (existingUrls.isNotEmpty) ...[
          _fieldLabel('Foto Saat Ini (${existingUrls.length})'),
          const SizedBox(height: 8),
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: existingUrls.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(
                    existingUrls[index],
                    width: 86,
                    height: 86,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 86,
                      height: 86,
                      color: KosKuyColors.ink100,
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: KosKuyColors.ink400,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (_pickedImages.isNotEmpty) ...[
          _fieldLabel('Foto Baru Dipilih (${_pickedImages.length}/6)'),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _pickedImages.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemBuilder: (context, idx) {
              final item = _pickedImages[idx];
              return Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(
                      item.bytes,
                      fit: BoxFit.cover,
                    ),
                  ),
                  if (idx == 0)
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Utama',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 5,
                    right: 5,
                    child: InkWell(
                      onTap: _isSubmitting
                          ? null
                          : () => setState(() => _pickedImages.removeAt(idx)),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
        ],
        if (_pickedImages.length < 6)
          InkWell(
            onTap: _isSubmitting ? null : _pickImages,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: KosKuyColors.ink50,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: KosKuyColors.ink200),
              ),
              child: Column(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: KosKuyColors.brand50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: KosKuyColors.brand100),
                    ),
                    child: const Icon(
                      Icons.add_photo_alternate_outlined,
                      color: KosKuyColors.brand600,
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _pickedImages.isEmpty
                        ? 'Pilih Foto Baru dari Galeri'
                        : 'Tambah Foto Lagi (${_pickedImages.length}/6)',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: KosKuyColors.ink900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Opsional • Format JPG atau PNG, maksimal 6 foto',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: KosKuyColors.ink500,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ===========================================================================
  // 6. STICKY BOTTOM ACTION BAR
  // ===========================================================================
  Widget _buildBottomActionBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: KosKuyColors.ink100)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: KosKuyColors.ink700,
                  side: const BorderSide(color: KosKuyColors.ink200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Batal',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: KosKuyColors.brand600,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const StadiumBorder(),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Simpan Perubahan',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // HELPER WIDGETS
  // ===========================================================================
  Widget _sectionCard({
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink950,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: KosKuyColors.ink500,
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: KosKuyColors.ink100),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: KosKuyColors.ink800,
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontSize: 13,
        color: KosKuyColors.ink400,
      ),
      filled: true,
      fillColor: KosKuyColors.ink50,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: KosKuyColors.ink200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: KosKuyColors.ink200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: KosKuyColors.brand600, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDC2626)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.5),
      ),
    );
  }
}