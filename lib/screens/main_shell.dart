import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../widgets/app_bottom_nav.dart';
import 'history/history_screen.dart';
import 'home/home_screen.dart';
import 'insight/insight_screen.dart';
import 'profile/profile_screen.dart';
import 'simulate/scan_screen.dart';

class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const List<Widget> _pages = [
    HomeScreen(),
    HistoryScreen(),
    ScanScreen(),
    InsightScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: state.currentTabIndex, children: _pages),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: state.currentTabIndex,
        strings: state.strings,
        onTap: state.setTab,
      ),
    );
  }
}
