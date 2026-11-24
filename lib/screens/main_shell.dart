import 'package:flutter/material.dart';

import '../theme.dart';
import 'about_screen.dart';
import 'camera_screen.dart';
import 'dictionary_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';

/// Kerangka utama: Beranda, Kamus, Riwayat, Tentang.
///
/// Kamera sengaja **bukan** tab. Bila kamera menjadi tab di dalam
/// [IndexedStack], pratinjau dan MediaPipe akan terus berjalan saat pengguna
/// pindah tab. Karena itu kamera dibuka sebagai layar penuh lewat tombol
/// mengambang, dan hanya muncul di Beranda serta Kamus.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _select(int i) => setState(() => _index = i);

  bool get _showCameraButton => _index <= 1;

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
      floatingActionButton: _showCameraButton
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CameraScreen()),
              ),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 2,
              highlightElevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
              icon: const Icon(Icons.photo_camera_rounded, size: 20),
              label: const Text(
                'Kamera',
                style: TextStyle(
                  fontFamily: AppText.fontFamily,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Kamus',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.info_outline_rounded),
            selectedIcon: Icon(Icons.info_rounded),
            label: 'Tentang',
          ),
        ],
      ),
    );
  }
}
