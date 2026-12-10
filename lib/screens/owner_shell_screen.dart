import 'package:flutter/material.dart';

import 'owner_bookings_screen.dart';
import 'owner_dashboard_screen.dart';
import 'owner_kos_screen.dart';
import 'profile_screen.dart';

class OwnerShellScreen extends StatefulWidget {
  const OwnerShellScreen({super.key});

  @override
  State<OwnerShellScreen> createState() => _OwnerShellScreenState();
}

class _OwnerShellScreenState extends State<OwnerShellScreen> {
  static const Color _ink950 = Color(0xFF0C1019);
  static const Color _ink400 = Color(0xFF9AA2B5);
  static const Color _ink100 = Color(0xFFEEF0F4);
  static const Color _brand600 = Color(0xFF4F46E5);

  int _currentIndex = 0;

  final GlobalKey _dashboardKey = GlobalKey();
  final GlobalKey _kosKey = GlobalKey();
  final GlobalKey _bookingsKey = GlobalKey();

  late final List<Widget> _pages = [
    OwnerDashboardScreen(key: _dashboardKey),
    OwnerKosScreen(key: _kosKey),
    OwnerBookingsScreen(key: _bookingsKey),
    const ProfileScreen(),
  ];

  final List<String> _tabs = const [
    'Ringkasan',
    'Properti',
    'Booking',
    'Akun',
  ];

  void _refreshTabState(GlobalKey key, List<String> methodNames) {
    final state = key.currentState;
    if (state == null) return;

    final dyn = state as dynamic;
    for (final method in methodNames) {
      try {
        if (method == 'refreshAll') {
          dyn.refreshAll();
          return;
        }
        if (method == 'refreshData') {
          dyn.refreshData();
          return;
        }
        if (method == 'refreshBookings') {
          dyn.refreshBookings();
          return;
        }
      } on NoSuchMethodError {
        continue;
      } catch (_) {
        continue;
      }
    }
  }

  void _onSelectTab(int index) {
    setState(() => _currentIndex = index);

    if (index == 0) {
      _refreshTabState(_dashboardKey, const ['refreshAll', 'refreshData']);
    } else if (index == 1) {
      _refreshTabState(_kosKey, const ['refreshData', 'refreshAll']);
    } else if (index == 2) {
      _refreshTabState(
        _bookingsKey,
        const ['refreshBookings', 'refreshData', 'refreshAll'],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _ink100)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: List.generate(_tabs.length, (index) {
                final isSelected = _currentIndex == index;
                return Expanded(
                  child: InkWell(
                    onTap: () => _onSelectTab(index),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: isSelected ? 24 : 0,
                          height: 3,
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: _brand600,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        Text(
                          _tabs[index],
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w500,
                            color: isSelected ? _ink950 : _ink400,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}