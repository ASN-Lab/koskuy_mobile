import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:koskuy_mobile/screens/chat_screen.dart';
import 'package:koskuy_mobile/screens/create_kos_screen.dart';
import 'package:koskuy_mobile/screens/home_screen.dart';
import 'package:koskuy_mobile/screens/kos_list_screen.dart';
import 'package:koskuy_mobile/screens/login_screen.dart';
import 'package:koskuy_mobile/screens/notification_screen.dart';
import 'package:koskuy_mobile/screens/owner_bookings_screen.dart';
import 'package:koskuy_mobile/screens/owner_dashboard_screen.dart';
import 'package:koskuy_mobile/screens/owner_kos_screen.dart';
import 'package:koskuy_mobile/screens/payment_screen.dart';
import 'package:koskuy_mobile/screens/profile_screen.dart';
import 'package:koskuy_mobile/screens/register_screen.dart';
import 'package:koskuy_mobile/screens/thrift_list_screen.dart';
import 'package:koskuy_mobile/services/api_service.dart';
import 'package:koskuy_mobile/services/auth_service.dart';
import 'package:koskuy_mobile/theme/app_theme.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KosKuy',
      debugShowCheckedModeBanner: false,
      theme: KosKuyTheme.light,
      initialRoute: '/',
      onGenerateRoute: (settings) {
        if (settings.name == '/chat') {
          final args = settings.arguments as Map<String, dynamic>;
          return MaterialPageRoute(
            builder: (context) => ChatScreen(
              kosId: args['kosId'] as int,
              ownerId: args['ownerId'] as int,
              recipientName: args['recipientName'] as String,
            ),
          );
        }
        if (settings.name == '/payment') {
          final args = settings.arguments as Map<String, dynamic>;
          return MaterialPageRoute(
            builder: (context) => PaymentScreen(
              type: args['type'],
              id: args['id'],
              title: args['title'],
            ),
          );
        }
        return null;
      },
      routes: {
        '/': (context) => const AuthWrapper(),
        '/home': (context) => const MainScreen(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/notifications': (context) => const NotificationScreen(),
        '/create-kos': (context) => const CreateKosScreen(),
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: AuthService.getToken(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.data != null
            ? const MainScreen()
            : const LoginScreen();
      },
    );
  }
}

class MainScreen extends StatefulWidget {
  final int initialIndex;

  const MainScreen({super.key, this.initialIndex = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  static const int _localBuild = 2; // ponytail: naikkan saat rilis; ganti ke package_info_plus bila perlu.
  static const String _localVersion = '1.0.1';
  late int _selectedIndex;
  String? _role;
  bool _loading = true;
  bool _updatePrompted = false;

  final GlobalKey<OwnerDashboardScreenState> _ownerDashboardKey =
      GlobalKey<OwnerDashboardScreenState>();
  final GlobalKey<OwnerKosScreenState> _ownerKosKey =
      GlobalKey<OwnerKosScreenState>();
  final GlobalKey<HomeScreenState> _homeScreenKey =
      GlobalKey<HomeScreenState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedIndex = widget.initialIndex;
    _loadRole();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadRole();
    }
  }

  Future<void> _checkForUpdate() async {
    if (_updatePrompted || !mounted) return;
    final info = await ApiService.getAppVersion();
    if (!mounted || info == null) return;
    final remoteBuild = int.tryParse(info['build']?.toString() ?? '') ?? 0;
    final minBuild = int.tryParse(info['min_build']?.toString() ?? '') ?? 0;
    final remoteVersion = info['version']?.toString() ?? '';
    final notes = info['notes']?.toString() ?? '';
    final apkUrl = info['apk_url']?.toString() ?? '';
    final force = info['force'] == true || _localBuild < minBuild;
    if (remoteBuild <= _localBuild || apkUrl.isEmpty) return;
    _updatePrompted = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: !force,
      builder: (ctx) => PopScope(
        canPop: !force,
        child: AlertDialog(
          title: const Text('Update tersedia'),
          content: Text('Versi $remoteVersion tersedia.\n$notes'),
          actions: [
            if (!force)
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Nanti')),
            FilledButton(
              onPressed: () async {
                final uri = Uri.parse(apkUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              child: const Text('Download'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadRole() async {
    // Selalu ambil role otoritatif dari server agar perubahan role oleh admin
    // langsung terdeteksi saat aplikasi dibuka. Cache lokal hanya fallback.
    String? role = await AuthService.getRole();

    try {
      final me = await ApiService.getMe();
      final serverRole = me['role']?.toString().trim().toLowerCase();
      if (serverRole != null && serverRole.isNotEmpty) {
        role = serverRole;
        await AuthService.saveRole(serverRole);
      }
    } catch (_) {
      // Offline / token invalid: pakai role cache.
    }

    if (!mounted) return;

    setState(() {
      _role = role?.trim().toLowerCase();
      _loading = false;
    });
  }

  void _refreshActiveTab(int index) {
    if (index == 0) {
      if (_role == 'owner' || _role == 'seller') {
        _ownerDashboardKey.currentState?.refreshAll();
      } else {
        _homeScreenKey.currentState?.refreshData();
      }
    } else if (index == 1 && _role == 'owner') {
      _ownerKosKey.currentState?.refreshData();
    }
  }

  void _switchTab(int index) {
    if (index >= 0 && index < _pages.length) {
      setState(() => _selectedIndex = index);
      _refreshActiveTab(index);
    }
  }

  List<Widget> get _pages {
    switch (_role) {
      case 'owner':
        return <Widget>[
          OwnerDashboardScreen(
            key: _ownerDashboardKey,
            onSwitchTab: _switchTab,
          ),
          OwnerKosScreen(
            key: _ownerKosKey,
          ),
          const OwnerBookingsScreen(),
          const ProfileScreen(),
        ];
      case 'seller':
        return <Widget>[
          OwnerDashboardScreen(
            key: _ownerDashboardKey,
            onSwitchTab: _switchTab,
          ),
          const ThriftListScreen(),
          const NotificationScreen(),
          const ProfileScreen(),
        ];
      default:
        return <Widget>[
          HomeScreen(
            key: _homeScreenKey,
            onSwitchTab: _switchTab,
          ),
          const KosListScreen(),
          const ThriftListScreen(),
          const ProfileScreen(),
        ];
    }
  }

  List<({IconData icon, IconData activeIcon, String label})> get _tabDefs {
    switch (_role) {
      case 'owner':
        return const [
          (
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Beranda',
          ),
          (
            icon: Icons.apartment_outlined,
            activeIcon: Icons.apartment_rounded,
            label: 'Properti',
          ),
          (
            icon: Icons.event_available_outlined,
            activeIcon: Icons.event_available_rounded,
            label: 'Booking',
          ),
          (
            icon: Icons.person_outline,
            activeIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ];
      case 'seller':
        return const [
          (
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Beranda',
          ),
          (
            icon: Icons.shopping_bag_outlined,
            activeIcon: Icons.shopping_bag_rounded,
            label: 'Thrift',
          ),
          (
            icon: Icons.notifications_none,
            activeIcon: Icons.notifications_rounded,
            label: 'Notifikasi',
          ),
          (
            icon: Icons.person_outline,
            activeIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ];
      default:
        return const [
          (
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Beranda',
          ),
          (
            icon: Icons.apartment_outlined,
            activeIcon: Icons.apartment_rounded,
            label: 'Kos',
          ),
          (
            icon: Icons.shopping_bag_outlined,
            activeIcon: Icons.shopping_bag_rounded,
            label: 'Thrift',
          ),
          (
            icon: Icons.person_outline,
            activeIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_selectedIndex >= _pages.length) _selectedIndex = 0;

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: _buildStandardBottomNav(),
    );
  }

  Widget _buildStandardBottomNav() {
    final tabs = _tabDefs;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: KosKuyColors.ink100),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF101828).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: BottomNavigationBar(
        items: tabs
            .map(
              (t) => BottomNavigationBarItem(
                icon: Icon(t.icon),
                activeIcon: Icon(t.activeIcon),
                label: t.label,
              ),
            )
            .toList(),
        currentIndex: _selectedIndex,
        selectedItemColor: KosKuyColors.brand600,
        unselectedItemColor: KosKuyColors.ink400,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 0,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 12,
        ),
        onTap: _switchTab,
      ),
    );
  }
}