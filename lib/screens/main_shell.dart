import 'package:flutter/material.dart';

import '../theme.dart';
import 'about_screen.dart';
import 'dictionary_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';

/// Kerangka utama dengan bottom navigation: Beranda, Kamus, Riwayat, Tentang.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onSelectTab: _select),
          const DictionaryScreen(),
          const HistoryScreen(),
          const AboutScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined, color: AppColors.muted),
            selectedIcon: Icon(Icons.home_rounded, color: AppColors.tealDark),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined, color: AppColors.muted),
            selectedIcon: Icon(Icons.menu_book_rounded, color: AppColors.tealDark),
            label: 'Kamus',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded, color: AppColors.muted),
            selectedIcon: Icon(Icons.history_rounded, color: AppColors.tealDark),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.info_outline_rounded, color: AppColors.muted),
            selectedIcon: Icon(Icons.info_rounded, color: AppColors.tealDark),
            label: 'Tentang',
          ),
        ],
      ),
    );
  }
}
