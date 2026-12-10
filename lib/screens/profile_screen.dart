import 'package:flutter/material.dart';
import 'package:koskuy_mobile/screens/edit_profile_screen.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import 'booking_history_screen.dart';
import 'kos_list_screen.dart';
import 'thrift_list_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color _ink950 = Color(0xFF0C1019);
  static const Color _accent100 = Color(0xFFD1FAE5);
  static const Color _accent500 = Color(0xFF10B981);
  static const Color _accent600 = Color(0xFF059669);

  Map<String, dynamic>? _user;
  bool _isLoading = true;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final user = await ProfileService.getProfile();
      if (!mounted) return;

      setState(() {
        _user = user;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);

      if (e.toString().contains('UNAUTHORIZED')) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/login',
          (route) => false,
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memuat data profil. Silakan coba lagi.'),
          backgroundColor: Color(0xFFE11D48),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _getUserName() {
    final name = (_user?['name'] ?? 'Pengguna').toString().trim();
    return name.isEmpty ? 'Pengguna' : name;
  }

  String _getEmail() {
    final email = (_user?['email'] ?? '').toString().trim();
    return email.isEmpty ? '-' : email;
  }

  String _getPhone() {
    final phone = _user?['phone'];
    if (phone == null || phone.toString().trim().isEmpty) {
      return 'Belum diisi';
    }
    return phone.toString().trim();
  }

  String _getRole() {
    final role = (_user?['role'] ?? 'student').toString().toLowerCase();
    switch (role) {
      case 'owner':
        return 'Pemilik Kos';
      case 'seller':
        return 'Penjual Thrift';
      case 'admin':
        return 'Administrator';
      default:
        return 'Mahasiswa';
    }
  }

  String _getInitials() {
    final name = _getUserName();
    if (name == 'Pengguna') return 'U';

    final words =
        name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    return words.isNotEmpty ? words[0][0].toUpperCase() : 'U';
  }

  String _getFirstName() {
    final name = _getUserName();
    if (name == 'Pengguna') return 'Pengguna';
    return name.split(RegExp(r'\s+')).first;
  }

  List<dynamic> _extractListItems(List<String> keys) {
    if (_user == null) return const [];
    for (final key in keys) {
      final raw = _user![key];
      if (raw is List) {
        return raw.whereType().toList();
      }
    }
    return const [];
  }

  String _extractCountLabel(List<String> countKeys, List<String> listKeys) {
    if (_user != null) {
      for (final key in countKeys) {
        final val = _user![key];
        if (val is int) return '$val';
        if (val != null && int.tryParse(val.toString()) != null) {
          return val.toString();
        }
      }
    }
    final items = _extractListItems(listKeys);
    return items.isNotEmpty ? '${items.length}' : '—';
  }

  Future<void> _openHistory({int initialTab = 0}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingHistoryScreen(initialTab: initialTab),
      ),
    );
    if (mounted) {
      await _loadProfile();
    }
  }

  Future<void> _editProfile() async {
    if (_user == null) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditProfileScreen(user: _user!),
      ),
    );

    if (result == true && mounted) {
      await _loadProfile();
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Keluar dari akun?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
            ),
          ),
          content: const Text(
            'Sesi kamu akan diakhiri. Kamu bisa masuk kembali kapan saja.',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: KosKuyColors.ink500,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Batal',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: KosKuyColors.ink600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Keluar',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoggingOut = true);

    try {
      await AuthService.logout();
      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/',
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoggingOut = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal keluar. Silakan coba lagi.'),
          backgroundColor: Color(0xFFE11D48),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildHeroProfileCard() {
    final purchasedCount = _extractCountLabel(
      ['purchased_count', 'bought_count', 'thrift_orders_count'],
      ['purchased_items', 'bought_thrift', 'purchased_thrift'],
    );
    final kosCount = _extractCountLabel(
      ['bookings_count', 'kos_count', 'my_kos_count'],
      ['bookings', 'my_kos', 'kos_list'],
    );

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
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: KosKuyColors.shadowCard,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -60,
            right: -45,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    KosKuyColors.brand500.withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -70,
            left: -50,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _accent500.withValues(alpha: 0.20),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        gradient: KosKuyColors.brandGradient,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                KosKuyColors.brand600.withValues(alpha: 0.45),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _getInitials(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _getUserName(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _getRole(),
                            style: const TextStyle(
                              color: Color(0xFF9AA2B5),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: _editProfile,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: const Icon(
                          Icons.edit_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Halo, ${_getFirstName()}!',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Pusat pengaturan akun, booking kos, dan barang thrift yang telah kamu beli.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF9AA2B5),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _heroStatTile(
                        label: 'Kos & Booking',
                        value: kosCount,
                        onTap: () => _openHistory(initialTab: 0),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _heroStatTile(
                        label: 'Barang Dibeli',
                        value: purchasedCount,
                        onTap: () => _openHistory(initialTab: 1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroStatTile({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF9AA2B5),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF9AA2B5),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    String title, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: KosKuyColors.ink900,
            letterSpacing: -0.3,
          ),
        ),
        if (actionLabel != null && onAction != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: KosKuyColors.brand600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOwnedAndBoughtSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        children: [
          _buildFeatureTile(
            icon: Icons.receipt_long_rounded,
            iconBg: KosKuyColors.brand50,
            iconColor: KosKuyColors.brand600,
            title: 'Riwayat Pesanan & Booking',
            subtitle: 'Pantau status booking kos & pembelian barang thrift',
            onTap: () => _openHistory(initialTab: 0),
          ),
          const Divider(height: 20, color: KosKuyColors.ink100),
          _buildFeatureTile(
            icon: Icons.notifications_none_rounded,
            iconBg: KosKuyColors.ink50,
            iconColor: KosKuyColors.ink700,
            title: 'Notifikasi & Pembaruan',
            subtitle: 'Informasi booking, transaksi, dan aktivitas akun',
            onTap: () => Navigator.pushNamed(context, '/notifications'),
          ),
          const Divider(height: 20, color: KosKuyColors.ink100),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const KosListScreen()),
                    );
                  },
                  icon: const Icon(Icons.apartment_outlined, size: 17),
                  label: const Text(
                    'Jelajahi Kos',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: KosKuyColors.brand600,
                    side: const BorderSide(color: KosKuyColors.brand200),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ThriftListScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.local_offer_outlined, size: 17),
                  label: const Text(
                    'Jelajahi Thrift',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent600,
                    side: const BorderSide(color: _accent100),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: KosKuyColors.ink900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: KosKuyColors.ink500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              color: KosKuyColors.ink400,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountInfo() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        children: [
          _buildInfoRow(
            icon: Icons.person_outline_rounded,
            title: 'Nama Lengkap',
            value: _getUserName(),
          ),
          const Divider(height: 22, color: KosKuyColors.ink100),
          _buildInfoRow(
            icon: Icons.email_outlined,
            title: 'Email',
            value: _getEmail(),
          ),
          const Divider(height: 22, color: KosKuyColors.ink100),
          _buildInfoRow(
            icon: Icons.phone_outlined,
            title: 'WhatsApp',
            value: _getPhone(),
          ),
          const Divider(height: 22, color: KosKuyColors.ink100),
          _buildInfoRow(
            icon: Icons.badge_outlined,
            title: 'Role Akun',
            value: _getRole(),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: KosKuyColors.brand50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: KosKuyColors.brand600,
            size: 19,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: KosKuyColors.ink500,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: KosKuyColors.ink900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton(
            onPressed: _editProfile,
            style: ElevatedButton.styleFrom(
              backgroundColor: KosKuyColors.brand600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            child: const Text(
              'Edit Profil',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton(
            onPressed: _isLoggingOut ? null : _logout,
            style: OutlinedButton.styleFrom(
              backgroundColor: const Color(0xFFFFF1F2),
              foregroundColor: const Color(0xFFBE123C),
              side: const BorderSide(color: Color(0xFFFECDD3)),
              shape: const StadiumBorder(),
            ),
            child: _isLoggingOut
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFBE123C),
                    ),
                  )
                : const Text(
                    'Keluar dari Akun',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileContent() {
    return RefreshIndicator(
      color: KosKuyColors.brand600,
      backgroundColor: Colors.white,
      onRefresh: _loadProfile,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          _buildHeroProfileCard(),
          const SizedBox(height: 22),
          _buildSectionHeader('Aktivitas & Barang Kamu'),
          const SizedBox(height: 12),
          _buildOwnedAndBoughtSection(),
          const SizedBox(height: 22),
          _buildSectionHeader('Informasi Akun'),
          const SizedBox(height: 12),
          _buildAccountInfo(),
          const SizedBox(height: 18),
          _buildActionButtons(),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'KosKuy',
              style: TextStyle(
                color: KosKuyColors.ink400,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: KosKuyColors.brand600,
                ),
              )
            : _user == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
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
                            const Icon(
                              Icons.cloud_off_outlined,
                              size: 46,
                              color: KosKuyColors.ink400,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Gagal memuat profil',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: KosKuyColors.ink900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Periksa koneksi lalu tarik ke bawah untuk memuat ulang.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: KosKuyColors.ink500,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _loadProfile,
                              icon:
                                  const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text(
                                'Coba Lagi',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: KosKuyColors.brand600,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : _buildProfileContent(),
      ),
    );
  }
}