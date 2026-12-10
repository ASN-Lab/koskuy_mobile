import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../config/api_config.dart';
import '../../models/kos.dart';
import '../../screens/chat_screen.dart';
import '../../theme/app_theme.dart';

class KosCard extends StatelessWidget {
  final Kos kos;
  final bool showChat;

  const KosCard({
    super.key,
    required this.kos,
    this.showChat = true,
  });

  // ==========================================
  // FORMAT HARGA
  // ==========================================

  String _formatPrice(int price) {
    return 'Rp ${price.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (match) => '.',
        )}';
  }

  // ==========================================
  // LABEL GENDER
  // ==========================================

  String _genderLabel(String gender) {
    switch (gender.toLowerCase()) {
      case 'putra':
        return 'Putra';
      case 'putri':
        return 'Putri';
      case 'campur':
        return 'Campur';
      default:
        return gender;
    }
  }

  // ==========================================
  // DAFTAR FASILITAS (RELASI + FALLBACK DESKRIPSI)
  // ==========================================

  List<String> _resolveFacilityNames() {
    final fromRelation = kos.facilities
        .map((f) => f.facilityName.trim())
        .where((name) => name.isNotEmpty)
        .toList();

    if (fromRelation.isNotEmpty) return fromRelation;

    final match = RegExp(
      r'(?:^|\n)Fasilitas:\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(kos.description.trim());

    if (match == null) return const [];

    return (match.group(1) ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  // ==========================================
  // URL FOTO
  // ==========================================

  String? _getImageUrl() {
    if (kos.images.isEmpty) return null;

    final base = ApiConfig.baseUrl.replaceFirst(RegExp(r'/$'), '');

    for (final image in kos.images) {
      final rawPath = image.imagePath.trim();
      if (rawPath.isNotEmpty) {
        final cleanPath = rawPath
            .replaceFirst(RegExp(r'^/?storage/'), '')
            .replaceFirst(RegExp(r'^/'), '');
        return '$base/storage/$cleanPath';
      }

      final rawUrl = image.url?.trim();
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

  // ==========================================
  // CHAT PEMILIK
  // ==========================================

  void _openChat(BuildContext context) {
    if (kos.owner == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          kosId: kos.id,
          ownerId: kos.owner!.id,
          recipientName: kos.owner!.name,
        ),
      ),
    );
  }

  // ==========================================
  // BUILD CARD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final allFacilities = _resolveFacilityNames();
    final visibleFacilities = allFacilities.take(2).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: KosKuyColors.ink100,
        ),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // FOTO DAN BADGE
          _buildImage(),

          // KONTEN KARTU
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // JUDUL (14px)
                      Text(
                        kos.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: KosKuyColors.ink900,
                          letterSpacing: -0.2,
                        ),
                      ),

                      const SizedBox(height: 4),

                      // ALAMAT (12px)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: KosKuyColors.ink400,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              kos.address.isNotEmpty
                                  ? kos.address
                                  : 'Alamat belum tersedia',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.25,
                                fontWeight: FontWeight.w400,
                                color: KosKuyColors.ink500,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // FASILITAS (11px)
                      if (visibleFacilities.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            ...visibleFacilities.map(_buildFacilityBadge),
                            if (allFacilities.length > 2)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: KosKuyColors.ink100,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '+${allFacilities.length - 2}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: KosKuyColors.ink500,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),

                  // HARGA (15px), NAMA PEMILIK (12px), DAN TOMBOL CHAT
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    _formatPrice(kos.pricePerMonth),
                                    style: const TextStyle(
                                      color: KosKuyColors.brand600,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  const Text(
                                    '/bln',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: KosKuyColors.ink400,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (kos.owner != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                kos.owner!.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.25,
                                  color: KosKuyColors.ink500,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      if (showChat) ...[
                        const SizedBox(width: 8),
                        _buildChatButton(
                          onTap: kos.owner == null
                              ? null
                              : () => _openChat(context),
                        ),
                      ],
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

  // ==========================================
  // FOTO KOS DAN BADGE
  // ==========================================

  Widget _buildImage() {
    final imgUrl = _getImageUrl();

    return SizedBox(
      height: 136,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (imgUrl != null)
            CachedNetworkImage(
              imageUrl: imgUrl,
              fit: BoxFit.cover,
              placeholder: (_, __) => _placeholder(),
              errorWidget: (_, __, ___) => _placeholder(),
            )
          else
            _placeholder(),

          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.20),
                  Colors.transparent,
                ],
              ),
            ),
          ),

          // BADGE GENDER (11px)
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _genderLabel(kos.genderType),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: KosKuyColors.ink800,
                ),
              ),
            ),
          ),

          // BADGE FULL (11px)
          if (!kos.isAvailable)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Full',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

          // DEKAT KAMPUS (11px)
          if (kos.latitude != null && kos.longitude != null)
            Positioned(
              bottom: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Dekat kampus',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: KosKuyColors.ink600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================
  // BADGE FASILITAS (11px)
  // ==========================================

  Widget _buildFacilityBadge(String name) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: KosKuyColors.ink100,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11,
          color: KosKuyColors.ink600,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ==========================================
  // TOMBOL CHAT SERAGAM
  // ==========================================

  Widget _buildChatButton({required VoidCallback? onTap}) {
    return Tooltip(
      message: 'Chat pemilik',
      child: Material(
        color: KosKuyColors.ink100,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: const SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              Icons.chat_bubble_outline,
              size: 16,
              color: KosKuyColors.ink700,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // PLACEHOLDER FOTO
  // ==========================================

  Widget _placeholder() {
    return Container(
      color: KosKuyColors.brand50,
      child: const Center(
        child: Icon(
          Icons.apartment_outlined,
          color: KosKuyColors.brand400,
          size: 34,
        ),
      ),
    );
  }
}