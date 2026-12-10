import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../models/kos.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'booking_screen.dart';
import 'chat_screen.dart';

class KosDetailScreen extends StatefulWidget {
  final int kosId;

  const KosDetailScreen({
    super.key,
    required this.kosId,
  });

  @override
  State<KosDetailScreen> createState() => _KosDetailScreenState();
}

class _KosDetailScreenState extends State<KosDetailScreen> {
  static const Color _ink950 = Color(0xFF0C1019);

  late Future<Kos> _future;
  final PageController _pageController = PageController();
  int _currentImage = 0;

  @override
  void initState() {
    super.initState();
    _future = ApiService.getKosDetail(widget.kosId);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final future = ApiService.getKosDetail(widget.kosId);
    setState(() {
      _currentImage = 0;
      _future = future;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    await future;
  }

  String _formatPrice(int price) {
    return 'Rp ${price.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (match) => '.',
        )}';
  }

  String _genderLabel(String genderType) {
    switch (genderType.toLowerCase()) {
      case 'putra':
      case 'male':
      case 'men':
        return 'Kos Putra';
      case 'putri':
      case 'female':
      case 'women':
        return 'Kos Putri';
      case 'campur':
      case 'mixed':
      case 'all':
        return 'Kos Campur';
      default:
        if (genderType.trim().isEmpty) return 'Umum';
        return genderType[0].toUpperCase() + genderType.substring(1);
    }
  }

  String _ownerInitials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'P';
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }

  String _resolveImageUrl(dynamic image) {
    final url = image.url?.toString() ?? '';
    if (url.isNotEmpty) return url;
    final path = image.imagePath?.toString() ?? '';
    return '${ApiConfig.storageUrl}/$path';
  }

  bool _hasValidPhone(Kos kos) {
    final phone = kos.owner?.phone?.trim() ?? '';
    return phone.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty;
  }

  int? _parseOwnerId(dynamic rawId) {
    if (rawId is int) return rawId;
    if (rawId != null) return int.tryParse(rawId.toString());
    return null;
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka tautan.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka tautan: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _launchWhatsApp(
      String phone, String title, String? ownerName) async {
    String number = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (number.startsWith('0')) {
      number = '62${number.substring(1)}';
    }
    if (number.isEmpty) return;

    final greeting = (ownerName != null && ownerName.trim().isNotEmpty)
        ? 'Halo ${ownerName.trim()}, saya tertarik dengan "$title" di KosKuy. Apakah kamar masih tersedia?'
        : 'Halo, saya tertarik dengan kos $title di KosKuy. Apakah kamar masih tersedia?';

    await _launchUrl(
      'https://wa.me/$number?text=${Uri.encodeComponent(greeting)}',
    );
  }

  Future<void> _shareKos(Kos kos) async {
    final webBaseUrl = ApiConfig.baseUrl.replaceAll('/api/v1', '');
    final shareText =
        '${kos.title} — ${_formatPrice(kos.pricePerMonth)}/bulan di KosKuy\n'
        'Alamat: ${kos.address.isNotEmpty ? kos.address : '-'}\n'
        '$webBaseUrl/kos/${kos.id}';

    await Clipboard.setData(ClipboardData(text: shareText));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Info & tautan kos disalin ke clipboard.'),
        backgroundColor: _ink950,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _openBooking(Kos kos) async {
    if (!kos.isAvailable) return;

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => BookingScreen(
          kosId: kos.id,
          kosTitle: kos.title,
          kosLocation: kos.address.isNotEmpty ? kos.address : null,
          kosPrice: '${_formatPrice(kos.pricePerMonth)} / bulan',
        ),
      ),
    );

    if (!mounted) return;
    if (result == true) {
      _refresh();
    }
  }

  Future<void> _openChat(Kos kos, {bool preferWhatsApp = false}) async {
    final owner = kos.owner;
    if (owner == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informasi pemilik kos tidak tersedia.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final hasPhone = _hasValidPhone(kos);

    if (preferWhatsApp) {
      if (hasPhone) {
        await _launchWhatsApp(owner.phone!, kos.title, owner.name);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nomor WhatsApp pemilik tidak tersedia.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final ownerId = _parseOwnerId(owner.id);
    if (ownerId == null) {
      if (hasPhone) {
        await _launchWhatsApp(owner.phone!, kos.title, owner.name);
      }
      return;
    }

    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            kosId: kos.id,
            ownerId: ownerId,
            recipientName: owner.name,
          ),
        ),
      );
    } catch (_) {
      if (hasPhone) {
        await _launchWhatsApp(owner.phone!, kos.title, owner.name);
      }
    }
  }

  Widget _buildChatActionButtons(Kos kos) {
    final hasPhone = _hasValidPhone(kos);

    final chatButton = SizedBox(
      height: 46,
      child: OutlinedButton.icon(
        onPressed: kos.owner == null ? null : () => _openChat(kos),
        icon: const Icon(
          Icons.chat_bubble_outline_rounded,
          size: 18,
        ),
        label: const Text(
          'Chat Penjual',
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: KosKuyColors.ink700,
          backgroundColor: Colors.white,
          side: const BorderSide(color: KosKuyColors.ink200),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const StadiumBorder(),
        ),
      ),
    );

    final waButton = SizedBox(
      height: 46,
      child: OutlinedButton.icon(
        onPressed: () => _openChat(kos, preferWhatsApp: true),
        icon: const Icon(
          Icons.forum_outlined,
          size: 17,
          color: KosKuyColors.accent700,
        ),
        label: const Text(
          'Chat via WhatsApp',
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: KosKuyColors.accent700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: KosKuyColors.accent700,
          backgroundColor: KosKuyColors.accent50,
          side: const BorderSide(color: KosKuyColors.accent100),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const StadiumBorder(),
        ),
      ),
    );

    if (!hasPhone) {
      return chatButton;
    }

    return Row(
      children: [
        Expanded(child: chatButton),
        const SizedBox(width: 10),
        Expanded(child: waButton),
      ],
    );
  }

  Widget _glassIconButton({
    required IconData icon,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _ink950.withValues(alpha: 0.62),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.18),
          ),
        ),
        child: Icon(icon, color: Colors.white, size: 19),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip, child: button);
    }
    return button;
  }

  Widget _buildHeroGallery(Kos kos) {
    final images = kos.images;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (images.isEmpty)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0C1019),
                  Color(0xFF141B2D),
                  Color(0xFF1E293B),
                ],
              ),
            ),
            alignment: Alignment.center,
            child: const Text(
              'Belum ada foto unggahan pemilik',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF9AA2B5),
              ),
            ),
          )
        else
          PageView.builder(
            controller: _pageController,
            itemCount: images.length,
            onPageChanged: (index) {
              setState(() => _currentImage = index);
            },
            itemBuilder: (context, index) {
              final imageUrl = _resolveImageUrl(images[index]);
              return CachedNetworkImage(
                imageUrl: imageUrl,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: _ink950,
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: KosKuyColors.brand500,
                      strokeWidth: 2.5,
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: const Color(0xFF141B2D),
                  alignment: Alignment.center,
                  child: const Text(
                    'Gambar gagal dimuat',
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ),
              );
            },
          ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.35, 0.72, 1.0],
                colors: [
                  _ink950.withValues(alpha: 0.50),
                  Colors.transparent,
                  Colors.transparent,
                  _ink950.withValues(alpha: 0.72),
                ],
              ),
            ),
          ),
        ),
        if (images.length > 1) ...[
          Positioned(
            left: 14,
            top: 0,
            bottom: 0,
            child: Center(
              child: _glassIconButton(
                icon: Icons.chevron_left_rounded,
                onTap: () {
                  final target = _currentImage > 0
                      ? _currentImage - 1
                      : images.length - 1;
                  _pageController.animateToPage(
                    target,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOut,
                  );
                },
              ),
            ),
          ),
          Positioned(
            right: 14,
            top: 0,
            bottom: 0,
            child: Center(
              child: _glassIconButton(
                icon: Icons.chevron_right_rounded,
                onTap: () {
                  final target = _currentImage < images.length - 1
                      ? _currentImage + 1
                      : 0;
                  _pageController.animateToPage(
                    target,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOut,
                  );
                },
              ),
            ),
          ),
        ],
        Positioned(
          left: 20,
          right: 20,
          bottom: 28,
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                decoration: BoxDecoration(
                  color: _ink950.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Text(
                  _genderLabel(kos.genderType),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                decoration: BoxDecoration(
                  color: kos.isAvailable
                      ? KosKuyColors.accent600.withValues(alpha: 0.92)
                      : const Color(0xFFE11D48).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  kos.isAvailable ? 'Tersedia' : 'Kamar Penuh',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (images.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _ink950.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Text(
                    'Foto ${_currentImage + 1}/${images.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildThumbnailStrip(Kos kos) {
    final images = kos.images;
    if (images.length <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: SizedBox(
        height: 62,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: images.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final isSelected = _currentImage == index;
            final thumbUrl = _resolveImageUrl(images[index]);
            return GestureDetector(
              onTap: () {
                setState(() => _currentImage = index);
                _pageController.animateToPage(
                  index,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 82,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? KosKuyColors.brand600
                        : KosKuyColors.ink200,
                    width: isSelected ? 2.2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Opacity(
                  opacity: isSelected ? 1.0 : 0.65,
                  child: CachedNetworkImage(
                    imageUrl: thumbUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => const ColoredBox(
                      color: KosKuyColors.ink100,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _sectionHeading(String title, {Widget? trailing}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 17.5,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildHeaderInfoCard(Kos kos) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            kos.title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
              height: 1.25,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: KosKuyColors.ink500,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  kos.address.isNotEmpty
                      ? kos.address
                      : 'Alamat belum tersedia.',
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    color: KosKuyColors.ink600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, color: KosKuyColors.ink100),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _quickHighlight(
                  label: 'Tipe',
                  value: _genderLabel(kos.genderType),
                  valueColor: KosKuyColors.ink900,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickHighlight(
                  label: 'Fasilitas',
                  value: '${kos.facilities.length} item',
                  valueColor: KosKuyColors.ink900,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickHighlight(
                  label: 'Status',
                  value: kos.isAvailable ? 'Tersedia' : 'Penuh',
                  valueColor: kos.isAvailable
                      ? KosKuyColors.accent600
                      : const Color(0xFFE11D48),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickHighlight({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: KosKuyColors.ink50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: KosKuyColors.ink100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: KosKuyColors.ink500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescription(Kos kos) {
    final text = kos.description.trim();
    final paragraphs = text.isEmpty
        ? const <String>[]
        : text
            .split(RegExp(r'\n\s*\n'))
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading('Tentang Kos Ini'),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: KosKuyColors.ink100),
            boxShadow: KosKuyColors.shadowSoft,
          ),
          child: paragraphs.isEmpty
              ? const Text(
                  'Pemilik belum menambahkan deskripsi detail untuk kos ini.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: KosKuyColors.ink400,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = 0; i < paragraphs.length; i++) ...[
                      Text(
                        paragraphs[i],
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          height: 1.65,
                          color: KosKuyColors.ink700,
                        ),
                      ),
                      if (i < paragraphs.length - 1) const SizedBox(height: 10),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildFacilities(Kos kos) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'Fasilitas Kamar & Umum',
          trailing: kos.facilities.isNotEmpty
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: KosKuyColors.brand50,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${kos.facilities.length} tersedia',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: KosKuyColors.brand600,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 10),
        if (kos.facilities.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: KosKuyColors.ink100),
            ),
            child: const Text(
              'Informasi fasilitas belum tersedia untuk listing ini.',
              style: TextStyle(
                fontSize: 13.5,
                color: KosKuyColors.ink500,
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kos.facilities.map((facility) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: KosKuyColors.ink200),
                ),
                child: Text(
                  facility.facilityName,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: KosKuyColors.ink800,
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildLocation(Kos kos) {
    final hasCoords = kos.latitude != null && kos.longitude != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading('Lokasi & Peta'),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: KosKuyColors.ink100),
            boxShadow: KosKuyColors.shadowSoft,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kos.address.isNotEmpty
                    ? kos.address
                    : 'Alamat belum tersedia.',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                  color: KosKuyColors.ink800,
                ),
              ),
              if (hasCoords) ...[
                const SizedBox(height: 4),
                Text(
                  'Koordinat: ${kos.latitude!.toStringAsFixed(5)}, ${kos.longitude!.toStringAsFixed(5)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: KosKuyColors.ink400,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (hasCoords)
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => _launchUrl(
                      'https://www.google.com/maps/search/?api=1&query=${kos.latitude},${kos.longitude}',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: KosKuyColors.brand600,
                      side: const BorderSide(color: KosKuyColors.brand200),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Buka di Google Maps',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
              else
                const Text(
                  'Pin lokasi peta belum ditambahkan oleh pemilik.',
                  style: TextStyle(
                    fontSize: 12,
                    color: KosKuyColors.ink400,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOwnerCard(Kos kos) {
    final owner = kos.owner;
    final hasPhone = _hasValidPhone(kos);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _ink950,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0C1019),
            Color(0xFF131A2C),
            Color(0xFF182038),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: KosKuyColors.shadowCard,
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PEMILIK KOS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: Color(0xFF9AA2B5),
            ),
          ),
          const SizedBox(height: 14),
          if (owner == null)
            const Text(
              'Informasi pemilik tidak tersedia.',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF9AA2B5),
              ),
            )
          else ...[
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: KosKuyColors.brandGradient,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _ownerInitials(owner.name),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        owner.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasPhone
                            ? owner.phone!.trim()
                            : 'Pemilik terdaftar di KosKuy',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF9AA2B5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildChatActionButtons(kos),
          ],
        ],
      ),
    );
  }

  Widget _buildSafetyTipsCard() {
    const tips = [
      'Kunjungi langsung atau cek kondisi kamar sebelum membayar.',
      'Minta foto dan video kamar terbaru ke pemilik.',
      'Pastikan biaya listrik, air, dan aturan kos jelas sejak awal.',
      'Simpan bukti pembayaran dan kesepakatan sewa.',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: KosKuyColors.ink100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tips aman bertransaksi',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < tips.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${i + 1}.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: KosKuyColors.ink500,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tips[i],
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: KosKuyColors.ink600,
                    ),
                  ),
                ),
              ],
            ),
            if (i < tips.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildStickyBottomBar(Kos kos) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: KosKuyColors.ink100),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF101828).withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Harga Sewa',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: KosKuyColors.ink500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(
                          _formatPrice(kos.pricePerMonth),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: KosKuyColors.ink900,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        '/bln',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: KosKuyColors.ink500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (kos.owner != null) ...[
              Tooltip(
                message: 'Chat Penjual',
                child: InkWell(
                  onTap: () => _openChat(kos),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: KosKuyColors.brand50,
                      shape: BoxShape.circle,
                      border: Border.all(color: KosKuyColors.brand200),
                    ),
                    child: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: KosKuyColors.brand600,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: kos.isAvailable ? () => _openBooking(kos) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: KosKuyColors.brand600,
                  disabledBackgroundColor: KosKuyColors.ink300,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  kos.isAvailable ? 'Booking Kos' : 'Penuh',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailScaffold(Kos kos) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      bottomNavigationBar: _buildStickyBottomBar(kos),
      body: RefreshIndicator(
        color: KosKuyColors.brand600,
        backgroundColor: Colors.white,
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              expandedHeight: 280,
              pinned: true,
              automaticallyImplyLeading: false,
              backgroundColor: _ink950,
              foregroundColor: Colors.white,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              leadingWidth: 56,
              leading: Center(
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: _glassIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Kembali',
                    onTap: () => Navigator.maybePop(context),
                  ),
                ),
              ),
              actions: [
                _glassIconButton(
                  icon: Icons.share_outlined,
                  tooltip: 'Bagikan Info Kos',
                  onTap: () => _shareKos(kos),
                ),
                const SizedBox(width: 16),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: _buildHeroGallery(kos),
              ),
            ),
            SliverToBoxAdapter(
              child: Transform.translate(
                offset: const Offset(0, -16),
                child: Container(
                  decoration: const BoxDecoration(
                    color: KosKuyColors.ink50,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildThumbnailStrip(kos),
                      _buildHeaderInfoCard(kos),
                      const SizedBox(height: 22),
                      _buildDescription(kos),
                      const SizedBox(height: 22),
                      _buildFacilities(kos),
                      const SizedBox(height: 22),
                      _buildLocation(kos),
                      const SizedBox(height: 22),
                      _buildOwnerCard(kos),
                      const SizedBox(height: 16),
                      _buildSafetyTipsCard(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Kos>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: KosKuyColors.ink50,
            body: Center(
              child: CircularProgressIndicator(
                color: KosKuyColors.brand600,
                strokeWidth: 2.5,
              ),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            backgroundColor: KosKuyColors.ink50,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: KosKuyColors.ink100),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Gagal memuat detail kos',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: KosKuyColors.ink900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${snapshot.error}'.replaceFirst('Exception: ', ''),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: KosKuyColors.ink500,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton(
                        onPressed: _refresh,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: KosKuyColors.brand600,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'Coba Lagi',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return _buildDetailScaffold(snapshot.data!);
      },
    );
  }
}