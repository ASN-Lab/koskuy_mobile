import 'package:flutter/material.dart';
import 'package:koskuy_mobile/repositories/koskuy_repository.dart';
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

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> rootMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Tangani HTTP 401 (sesi tidak valid / token kedaluwarsa) secara global
  ApiService.onUnauthorized = () {
    rootMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: const Text('Sesi tidak valid, silakan login kembali.'),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
    rootNavigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
      (route) => false,
    );
  };

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KosKuy',
      navigatorKey: rootNavigatorKey,
      scaffoldMessengerKey: rootMessengerKey,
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

class _MainScreenState extends State<MainScreen> {
  late int _selectedIndex;
  String? _role;
  bool _loading = true;

  final GlobalKey<OwnerDashboardScreenState> _ownerDashboardKey =
      GlobalKey<OwnerDashboardScreenState>();
  final GlobalKey<OwnerKosScreenState> _ownerKosKey =
      GlobalKey<OwnerKosScreenState>();
  final GlobalKey<HomeScreenState> _homeScreenKey =
      GlobalKey<HomeScreenState>();

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _loadRole();
    _autoSyncOfflineQueue();
  }

  Future<void> _autoSyncOfflineQueue() async {
    try {
      final report = await KosKuyRepository().syncPending();
      if (report.sent > 0 && mounted) {
        rootMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              '${report.sent} pengajuan booking offline berhasil disinkronkan.',
            ),
            backgroundColor: KosKuyColors.accent600,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _loadRole() async {
    var role = await AuthService.getRole();

    if (role == null ||
        role.trim().isEmpty ||
        role.trim().toLowerCase() == 'student') {
      try {
        final me = await ApiService.getMe();
        final serverRole = me['role']?.toString().trim().toLowerCase();
        if (serverRole != null && serverRole.isNotEmpty) {
          role = serverRole;
          await AuthService.saveRole(serverRole);
        }
      } catch (_) {}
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