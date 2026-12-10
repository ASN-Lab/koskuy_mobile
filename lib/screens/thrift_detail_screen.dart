import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../models/thrift.dart';
import '../services/api_service.dart';
import 'chat_screen.dart';
import 'payment_screen.dart';

class ThriftDetailScreen extends StatefulWidget {
  final int productId;

  const ThriftDetailScreen({
    super.key,
    required this.productId,
  });

  @override
  State<ThriftDetailScreen> createState() => _ThriftDetailScreenState();
}

class _ThriftDetailScreenState extends State<ThriftDetailScreen> {
  // Design System KosKuy
  static const Color _ink950 = Color(0xFF0C1019);
  static const Color _ink900 = Color(0xFF171C2B);
  static const Color _ink800 = Color(0xFF262D3F);
  static const Color _ink700 = Color(0xFF3B4358);
  static const Color _ink600 = Color(0xFF515A72);
  static const Color _ink500 = Color(0xFF6F7891);
  static const Color _ink400 = Color(0xFF9AA2B5);
  static const Color _ink200 = Color(0xFFE0E3EA);
  static const Color _ink100 = Color(0xFFEEF0F4);
  static const Color _ink50 = Color(0xFFF7F8FA);

  static const Color _brand50 = Color(0xFFEEF2FF);
  static const Color _brand200 = Color(0xFFC7D2FE);
  static const Color _brand600 = Color(0xFF4F46E5);
  static const Color _brand700 = Color(0xFF4338CA);

  static const Color _accent50 = Color(0xFFECFDF5);
  static const Color _accent100 = Color(0xFFD1FAE5);
  static const Color _accent400 = Color(0xFF34D399);
  static const Color _accent500 = Color(0xFF10B981);
  static const Color _accent600 = Color(0xFF059669);
  static const Color _accent700 = Color(0xFF047857);

  static const Color _sun100 = Color(0xFFFEF3C7);
  static const Color _sun200 = Color(0xFFFDE68A);
  static const Color _sun700 = Color(0xFFB45309);

  late Future<ThriftProduct> _future;
  late Future _reviewsFuture;

  final PageController _pageController = PageController();
  final TextEditingController _commentController = TextEditingController();

  int _currentImage = 0;
  int _selectedRating = 5;
  bool _isBuying = false;
  bool _isSubmittingReview = false;
  bool _isOpeningChat = false;

  @override
  void initState() {
    super.initState();
    _future = ApiService.getThriftDetail(widget.productId);
    _reviewsFuture = _loadReviewsSafe();
  }

  Future _loadReviewsSafe() async {
    try {
      return await ApiService.getThriftReviews(widget.productId);
    } catch (_) {
      return {
        'average_rating': 0.0,
        'total_reviews': 0,
        'reviews': [],
      };
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final future = ApiService.getThriftDetail(widget.productId);
    setState(() {
      _currentImage = 0;
      _future = future;
      _reviewsFuture = _loadReviewsSafe();
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    try {
      await future;
    } catch (_) {
      // Ditangani oleh FutureBuilder jika terjadi error.
    }
  }

  void _goToImage(int index) {
    setState(() => _currentImage = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _resolveImageUrl(dynamic image) {
    final url = image.url?.toString() ?? '';
    if (url.isNotEmpty) return url;
    final path = image.imagePath?.toString() ?? '';
    return '${ApiConfig.storageUrl}/$path';
  }

  bool _hasValidPhone(ThriftProduct product) {
    final phone = product.seller?.phone?.trim() ?? '';
    return phone.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty;
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.red.shade600 : _ink900,
      ),
    );
  }

  int? _parseSellerId(dynamic rawId) {
    if (rawId is int) return rawId;
    if (rawId != null) return int.tryParse(rawId.toString());
    return null;
  }

  Future<void> _openSellerChat(
    ThriftProduct product, {
    bool preferWhatsApp = false,
  }) async {
    if (_isOpeningChat) return;

    final seller = product.seller;
    if (seller == null) {
      _showSnack('Informasi penjual tidak tersedia.', isError: true);
      return;
    }

    final hasPhone = _hasValidPhone(product);

    if (preferWhatsApp) {
      if (hasPhone) {
        await _launchWhatsApp(seller.phone!, seller.name, product.title);
      } else {
        _showSnack('Nomor WhatsApp penjual tidak tersedia.', isError: true);
      }
      return;
    }

    final int? sellerId = _parseSellerId(seller.id);
    if (sellerId == null) {
      if (hasPhone) {
        await _launchWhatsApp(seller.phone!, seller.name, product.title);
      } else {
        _showSnack('ID penjual tidak valid untuk memulai chat.', isError: true);
      }
      return;
    }

    setState(() => _isOpeningChat = true);

    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            kosId: product.id,
            ownerId: sellerId,
            recipientName: seller.name,
          ),
        ),
      );
    } catch (e) {
      if (hasPhone) {
        await _launchWhatsApp(seller.phone!, seller.name, product.title);
      } else {
        final detail = e.toString().replaceFirst('Exception: ', '');
        _showSnack(
          detail.isNotEmpty
              ? 'Gagal membuka chat: $detail'
              : 'Gagal membuka layar chat penjual.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isOpeningChat = false);
      }
    }
  }

  Future<bool?> _showCheckoutConfirmSheet(ThriftProduct product) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _ink200,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'KONFIRMASI CHECKOUT',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: _ink400,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Periksa Detail Pesanan',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: _ink900,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _ink50,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _ink200),
                  ),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.title,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: _ink900,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  product.seller != null
                                      ? 'Penjual: ${product.seller!.name}'
                                      : 'Kondisi: ${product.conditionStatus.isNotEmpty ? product.formattedCondition : '-'}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: _ink500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Rp ${product.formattedPrice}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _ink900,
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: _ink200),
                      ),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Biaya Layanan KosKuy',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: _ink500,
                            ),
                          ),
                          Text(
                            'Gratis (Rp 0)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _accent700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Pembayaran',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: _ink800,
                            ),
                          ),
                          Text(
                            'Rp ${product.formattedPrice}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _accent700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(sheetContext, true),
                    icon: const Icon(Icons.lock_outline_rounded, size: 18),
                    label: const Text(
                      'Lanjut ke Pembayaran',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brand600,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheetContext, false),
                    style: TextButton.styleFrom(
                      foregroundColor: _ink600,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Batal',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _buyProduct(ThriftProduct product) async {
    if (_isBuying) return;

    if (product.isSold) {
      _showSnack('Maaf, barang ini sudah terjual.');
      return;
    }

    final confirmed = await _showCheckoutConfirmSheet(product);
    if (confirmed != true || !mounted) return;

    setState(() => _isBuying = true);

    try {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentScreen(
            type: 'thrift',
            id: product.id,
            title: product.title,
          ),
        ),
      );

      if (!mounted) return;
      if (result == true) {
        _showSnack(
          'Pesanan tercatat di Riwayat. Kamu bisa melanjutkannya dari sana.',
        );
      }
      await _refresh();
    } catch (e) {
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isBuying = false);
      }
    }
  }

  Future<void> _submitReview() async {
    if (_isSubmittingReview) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSubmittingReview = true);

    try {
      await ApiService.submitThriftReview(
        productId: widget.productId,
        rating: _selectedRating,
        comment: _commentController.text,
      );

      if (!mounted) return;

      _commentController.clear();
      setState(() {
        _selectedRating = 5;
        _reviewsFuture = _loadReviewsSafe();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ulasan dan rating berhasil dikirim.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _accent600,
        ),
      );
    } catch (e) {
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmittingReview = false);
      }
    }
  }

  void _shareProduct(ThriftProduct product) {
    final text =
        'Cek "${product.title}" (Rp ${product.formattedPrice}) di Thrift KosKuy!';
    Clipboard.setData(ClipboardData(text: text));
    _showSnack('Info & tautan barang disalin ke clipboard.');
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ThriftProduct>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: _ink50,
            body: Center(
              child: CircularProgressIndicator(
                color: _accent600,
                strokeWidth: 2.5,
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return _buildErrorState(snapshot.error.toString());
        }

        if (!snapshot.hasData) {
          return _buildErrorState('Data produk tidak ditemukan.');
        }

        return _buildDetailScaffold(snapshot.data!);
      },
    );
  }

  Widget _buildDetailScaffold(ThriftProduct product) {
    return Scaffold(
      backgroundColor: _ink50,
      bottomNavigationBar: _buildMobileBottomBar(product),
      body: RefreshIndicator(
        color: _accent600,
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
                  tooltip: 'Bagikan Barang',
                  onTap: () => _shareProduct(product),
                ),
                const SizedBox(width: 16),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: _buildHeroGallery(product),
              ),
            ),
            SliverToBoxAdapter(
              child: Transform.translate(
                offset: const Offset(0, -16),
                child: Container(
                  decoration: const BoxDecoration(
                    color: _ink50,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildThumbnailStrip(product),
                      _buildInfoSection(product),
                      const SizedBox(height: 18),
                      _buildPriceAndActionCard(product),
                      const SizedBox(height: 16),
                      _buildSellerCard(product),
                      const SizedBox(height: 16),
                      _buildReviewsSection(),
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

  Widget _buildHeroGallery(ThriftProduct product) {
    final images = product.images;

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
              'Belum ada foto unggahan penjual',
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
                      color: _accent500,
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
                  final target =
                      _currentImage > 0 ? _currentImage - 1 : images.length - 1;
                  _goToImage(target);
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
                  final target =
                      _currentImage < images.length - 1 ? _currentImage + 1 : 0;
                  _goToImage(target);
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
                  color: product.isSold
                      ? _ink950.withValues(alpha: 0.82)
                      : _accent600.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  product.isSold ? 'Terjual' : 'Tersedia',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (product.category != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _ink950.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Text(
                      product.category!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (images.isNotEmpty) ...[
                const SizedBox(width: 8),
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
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildThumbnailStrip(ThriftProduct product) {
    final images = product.images;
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
              onTap: () => _goToImage(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 82,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected ? _accent600 : _ink200,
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
                      color: _ink100,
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

  Widget _buildInfoSection(ThriftProduct product) {
    final description = product.description.trim();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _ink100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            product.title,
            style: const TextStyle(
              fontSize: 22,
              height: 1.25,
              fontWeight: FontWeight.w800,
              color: _ink900,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildConditionBadge(product),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _ink100,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _ink200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: _ink600,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Diunggah ${_formatDate(product.createdAt)}',
                      style: const TextStyle(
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
          const SizedBox(height: 16),
          Text(
            description.isEmpty
                ? 'Penjual belum menambahkan deskripsi untuk barang ini.'
                : description,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.65,
              color: description.isEmpty ? _ink400 : _ink600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceAndActionCard(ThriftProduct product) {
    final hasPhone = _hasValidPhone(product);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _ink100),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF101828).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_accent600, _accent500],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HARGA BARANG',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Rp ${product.formattedPrice}',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'KosKuy tidak memotong komisi dari penjual.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (product.isSold)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: _ink900,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'Terjual',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else ...[
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _isBuying ? null : () => _buyProduct(product),
                      icon: _isBuying
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.shopping_cart_outlined, size: 20),
                      label: Text(
                        _isBuying ? 'Memproses...' : 'Beli Sekarang',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _brand600,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: (product.seller == null || _isOpeningChat)
                          ? null
                          : () => _openSellerChat(product),
                      icon: _isOpeningChat
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _ink700,
                              ),
                            )
                          : const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 19,
                            ),
                      label: Text(
                        _isOpeningChat ? 'Membuka Chat...' : 'Chat Penjual',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _ink700,
                        side: const BorderSide(color: _ink200),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                  if (hasPhone) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: () => _openSellerChat(
                          product,
                          preferWhatsApp: true,
                        ),
                        icon: const Icon(
                          Icons.forum_outlined,
                          size: 17,
                          color: _accent700,
                        ),
                        label: const Text(
                          'Chat via WhatsApp',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _accent700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _accent700,
                          backgroundColor: _accent50,
                          side: const BorderSide(color: _accent100),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 10),
                SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () => _shareProduct(product),
                    icon: const Icon(Icons.share_outlined, size: 17),
                    label: const Text(
                      'Bagikan Barang',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _ink700,
                      side: const BorderSide(color: _ink200),
                      shape: const StadiumBorder(),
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

  Widget _buildSellerCard(ThriftProduct product) {
    if (product.seller == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _ink100),
        ),
        child: const Text(
          'Informasi penjual tidak tersedia untuk barang ini.',
          style: TextStyle(fontSize: 13, color: _ink500),
        ),
      );
    }

    final seller = product.seller!;
    return FutureBuilder(
      future: _reviewsFuture,
      builder: (context, reviewSnap) {
        final avgRating = reviewSnap.data?['average_rating'] ?? 0.0;
        final totalReviews =
            int.tryParse(reviewSnap.data?['total_reviews']?.toString() ?? '0') ??
                0;
        final ratingText = totalReviews > 0 ? '$avgRating' : 'Baru';

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _ink100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PENJUAL',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: _ink400,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _accent100,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _initials(seller.name),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _accent700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          seller.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _ink900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          seller.phone ?? seller.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: _ink400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _ink50,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Status',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _ink400,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Terverifikasi',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _ink900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _ink50,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Rating',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _ink400,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                ratingText,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: _ink900,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.star_rounded,
                                size: 16,
                                color: Color(0xFFFBBF24),
                              ),
                            ],
                          ),
                        ],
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
  }

  Widget _buildReviewsSection() {
    return FutureBuilder(
      future: _reviewsFuture,
      builder: (context, snapshot) {
        final data = snapshot.data ?? {};
        final avgRating = data['average_rating'] ?? 0.0;
        final totalReviews =
            int.tryParse(data['total_reviews']?.toString() ?? '0') ?? 0;
        final List reviews =
            (data['reviews'] is List) ? (data['reviews'] as List) : [];

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _ink100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'ULASAN & RATING',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: _ink400,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _sun100,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: Color(0xFFF59E0B),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          totalReviews > 0
                              ? '$avgRating ($totalReviews ulasan)'
                              : 'Belum ada ulasan',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _sun700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _ink50,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _ink200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Beri Penilaian',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _ink800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: List.generate(5, (index) {
                        final starValue = index + 1;
                        final isSelected = starValue <= _selectedRating;
                        return GestureDetector(
                          onTap: () {
                            setState(() => _selectedRating = starValue);
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Icon(
                              isSelected
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 28,
                              color: isSelected
                                  ? const Color(0xFFFBBF24)
                                  : _ink400,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _commentController,
                      maxLines: 3,
                      minLines: 2,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: _ink900,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Tulis komentar tentang kondisi barang atau penjual...',
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          color: _ink400,
                        ),
                        filled: true,
                        fillColor: Colors.white,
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
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: _accent600,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed:
                            _isSubmittingReview ? null : _submitReview,
                        icon: _isSubmittingReview
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 16),
                        label: Text(
                          _isSubmittingReview
                              ? 'Mengirim...'
                              : 'Kirim Ulasan',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent600,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (reviews.isNotEmpty) ...[
                const SizedBox(height: 16),
                ...reviews.map((review) {
                  final user = review['user'];
                  final String userName = user is Map
                      ? (user['name']?.toString() ?? 'Pengguna')
                      : 'Pengguna';
                  final int rating =
                      int.tryParse(review['rating']?.toString() ?? '5') ?? 5;
                  final String comment =
                      review['comment']?.toString().trim() ?? '';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _ink50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _ink100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: _accent100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _initials(userName),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _accent700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: _ink900,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(5, (i) {
                                return Icon(
                                  i < rating
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 14,
                                  color: i < rating
                                      ? const Color(0xFFFBBF24)
                                      : _ink400,
                                );
                              }),
                            ),
                          ],
                        ),
                        if (comment.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            comment,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: _ink600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildSafetyTipsCard() {
    const tips = [
      'Cek kondisi fisik barang saat terima.',
      'Sepakati titik temu yang aman dan ramai.',
      'Bayar hanya setelah barang sesuai.',
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _ink50,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _ink200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tips transaksi aman',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink900,
            ),
          ),
          const SizedBox(height: 14),
          ...tips.map(
            (tip) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: _accent400,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tip,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: _ink600,
                      ),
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

  Widget _buildMobileBottomBar(ThriftProduct product) {
    final hasPhone = _hasValidPhone(product);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: _ink100),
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
                  Text(
                    'Rp ${product.formattedPrice}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _accent700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    product.conditionStatus.isNotEmpty
                        ? product.formattedCondition
                        : 'Kondisi tidak dicantumkan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: _ink500,
                    ),
                  ),
                ],
              ),
            ),
            if (product.seller != null) ...[
              const SizedBox(width: 10),
              if (hasPhone && !product.isSold) ...[
                Tooltip(
                  message: 'Chat via WhatsApp',
                  child: InkWell(
                    onTap: () => _openSellerChat(
                      product,
                      preferWhatsApp: true,
                    ),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _accent50,
                        shape: BoxShape.circle,
                        border: Border.all(color: _accent100),
                      ),
                      child: const Icon(
                        Icons.forum_outlined,
                        color: _accent700,
                        size: 19,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              ElevatedButton.icon(
                onPressed: (product.isSold || _isOpeningChat)
                    ? null
                    : () => _openSellerChat(product),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                label: Text(
                  _isOpeningChat ? 'Membuka...' : 'Chat Penjual',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent600,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildConditionBadge(ThriftProduct product) {
    final status = product.conditionStatus;
    final label = status.isNotEmpty
        ? product.formattedCondition
        : 'Kondisi tidak dicantumkan';
    final lower = status.toLowerCase();

    Color bg = _ink100;
    Color text = _ink600;
    Color border = _ink200;

    if (lower.contains('baru') ||
        lower.contains('mulus') ||
        lower.contains('like_new')) {
      bg = _accent50;
      text = _accent700;
      border = _accent100;
    } else if (lower.contains('baik') || lower.contains('good')) {
      bg = _brand50;
      text = _brand700;
      border = _brand200;
    } else if (lower.contains('minus') ||
        lower.contains('fair') ||
        lower.contains('bekas')) {
      bg = _sun100;
      text = _sun700;
      border = _sun200;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_outlined, size: 14, color: text),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: text,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '-';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'P';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  Widget _buildErrorState(String message) {
    return Scaffold(
      backgroundColor: _ink50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: _ink900),
        ),
        title: const Text(
          'Detail Barang',
          style: TextStyle(
            color: _ink900,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEEEE),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFE5484D),
                  size: 38,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Gagal Memuat Produk',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _ink900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _ink500,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent600,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _launchWhatsApp(
    String phone,
    String sellerName,
    String title,
  ) async {
    String cleanedPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanedPhone.startsWith('0')) {
      cleanedPhone = '62${cleanedPhone.substring(1)}';
    }
    if (cleanedPhone.isEmpty) {
      _showSnack('Nomor WhatsApp penjual tidak valid.', isError: true);
      return;
    }

    final message = Uri.encodeComponent(
      'Halo $sellerName, saya tertarik dengan "$title" di KosKuy. Apakah masih tersedia?',
    );
    final uri = Uri.parse('https://wa.me/$cleanedPhone?text=$message');

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        _showSnack('Tidak dapat membuka WhatsApp.', isError: true);
      }
    } catch (_) {
      _showSnack('Terjadi kesalahan saat membuka WhatsApp.', isError: true);
    }
  }
}