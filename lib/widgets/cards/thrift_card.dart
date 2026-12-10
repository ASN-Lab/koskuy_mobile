import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../config/api_config.dart';
import '../../models/thrift.dart';
import '../../theme/app_theme.dart';

class ThriftCard extends StatelessWidget {
  final ThriftProduct product;
  final VoidCallback? onTap;
  final VoidCallback? onChatTap;

  // Design System KosKuy
  static const Color _ink950 = Color(0xFF0C1019);
  static const Color _ink900 = Color(0xFF171C2B);
  static const Color _ink700 = Color(0xFF3B4358);
  static const Color _ink600 = Color(0xFF515A72);
  static const Color _ink500 = Color(0xFF6F7891);
  static const Color _ink100 = Color(0xFFEEF0F4);

  static const Color _brand50 = Color(0xFFEEF2FF);
  static const Color _brand200 = Color(0xFFC7D2FE);

  static const Color _accent50 = Color(0xFFECFDF5);
  static const Color _accent100 = Color(0xFFD1FAE5);
  static const Color _accent500 = Color(0xFF10B981);
  static const Color _accent600 = Color(0xFF059669);
  static const Color _accent700 = Color(0xFF047857);

  static const Color _sun100 = Color(0xFFFEF3C7);
  static const Color _sun200 = Color(0xFFFDE68A);
  static const Color _sun700 = Color(0xFFB45309);

  const ThriftCard({
    super.key,
    required this.product,
    this.onTap,
    this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _ink100, width: 1),
          boxShadow: KosKuyColors.shadowSoft,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Bagian Media / Gambar (disamakan dengan KosCard: 136px)
            SizedBox(
              height: 136,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildImage(),

                  // Gradasi atas
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 60,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            _ink950.withValues(alpha: 0.25),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Badge kiri atas: "Baru" & "Terjual" (11px)
                  if (product.isNew || product.isSold)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          if (product.isNew)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _accent600,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Baru',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (product.isSold)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _ink900,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Terjual',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                  // Badge kanan bawah: Kategori (11px)
                  if (product.category != null)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.70),
                              ),
                            ),
                            child: Text(
                              product.category!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _ink700,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 2. Bagian Konten (disamakan dengan KosCard)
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
                        // Judul Produk (14px)
                        Text(
                          product.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: _ink900,
                            letterSpacing: -0.2,
                          ),
                        ),

                        const SizedBox(height: 6),

                        // Pill Badge Status Kondisi (11px)
                        _buildConditionBadge(product.conditionStatus),
                      ],
                    ),

                    // Footer: Harga (15px) + Nama Penjual (12px) & Tombol Chat
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Rp ${product.formattedPrice}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: _accent700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              if (product.seller != null &&
                                  product.seller!.name.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  product.shortSellerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.25,
                                    fontWeight: FontWeight.w400,
                                    color: _ink500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Chat penjual',
                          child: Material(
                            color: KosKuyColors.ink100,
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: onChatTap ?? onTap,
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
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage() {
    if (product.images.isEmpty) {
      return _buildFallbackImage();
    }

    final img = product.images.first;
    final imageUrl = (img.url != null && img.url!.isNotEmpty)
        ? img.url!
        : '${ApiConfig.storageUrl}/${img.imagePath}';

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      placeholder: (_, __) => _buildFallbackImage(),
      errorWidget: (_, __, ___) => _buildFallbackImage(),
    );
  }

  Widget _buildFallbackImage() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFEEF2FF),
            Color(0xFFF5F3FF),
            Color(0xFFECFDF5),
          ],
          stops: [0.0, 0.5, 1.0],
        ),
      ),
      child: Center(
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF101828).withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            _categoryIcon(product.category?.slug),
            color: _accent500,
            size: 24,
          ),
        ),
      ),
    );
  }

  Widget _buildConditionBadge(String status) {
    final label = status.isNotEmpty
        ? product.formattedCondition
        : 'Kondisi tidak dicantumkan';
    final lower = status.toLowerCase();

    Color bg = _ink100;
    Color text = _ink600;
    Color border = const Color(0xFFE0E3EA);

    if (lower.contains('baru') ||
        lower.contains('mulus') ||
        lower.contains('like_new')) {
      bg = _accent50;
      text = _accent700;
      border = _accent100;
    } else if (lower.contains('baik') || lower.contains('good')) {
      bg = _brand50;
      text = const Color(0xFF4338CA);
      border = _brand200;
    } else if (lower.contains('minus') ||
        lower.contains('fair') ||
        lower.contains('bekas')) {
      bg = _sun100;
      text = _sun700;
      border = _sun200;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border, width: 1),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
    );
  }

  IconData _categoryIcon(String? slug) {
    final s = (slug ?? '').toLowerCase();
    if (s.contains('elektronik') || s.contains('gadget')) {
      return Icons.devices_outlined;
    }
    if (s.contains('furnitur') ||
        s.contains('perabot') ||
        s.contains('kamar')) {
      return Icons.chair_outlined;
    }
    if (s.contains('buku') || s.contains('kuliah')) {
      return Icons.menu_book_outlined;
    }
    if (s.contains('pakaian') || s.contains('fashion')) {
      return Icons.checkroom_outlined;
    }
    if (s.contains('dapur') || s.contains('masak')) {
      return Icons.kitchen_outlined;
    }
    return Icons.local_offer_outlined;
  }
}