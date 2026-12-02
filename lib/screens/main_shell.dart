import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'camera_screen.dart';
import 'dictionary_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

/// Kerangka utama: Beranda, Kamus, Kamera, Riwayat, dan Akun.
///
/// Kamera berada di tengah karena merupakan aksi utama aplikasi. Walaupun
/// tampil sebagai tab, [CameraScreen] **tidak** dimasukkan ke [IndexedStack]:
/// layar itu hanya dibangun saat tab kamera dipilih, sehingga kamera dan
/// MediaPipe benar-benar berhenti ketika pengguna pindah tab. Tab lain tetap
/// mempertahankan posisi gulir dan state-nya.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _cameraIndex = 2;

  int _index = 0;

  bool get _isCamera => _index == _cameraIndex;

  /// Indeks untuk [IndexedStack] yang hanya berisi empat tab non-kamera.
  int get _stackIndex => _index < _cameraIndex ? _index : _index - 1;

  void _select(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Kamera adalah tab, bukan layar terpisah. Tombol kembali dari tab mana
      // pun harus kembali ke Beranda lebih dulu, bukan langsung menutup app.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) _select(0);
      },
      child: Scaffold(
        body: _isCamera
            ? const CameraScreen()
            : AnnotatedRegion<SystemUiOverlayStyle>(
                // Beranda tidak punya AppBar, jadi status bar harus dibuat
                // gelap secara eksplisit agar ikon tidak tertinggal putih
                // setelah keluar dari layar kamera.
                value: SystemUiOverlayStyle.dark,
                child: IndexedStack(
                  index: _stackIndex,
                  children: [
                    HomeScreen(onSelectTab: _select),
                    const DictionaryScreen(),
                    HistoryScreen(onOpenCamera: () => _select(_cameraIndex)),
                    const ProfileScreen(),
                  ],
                ),
              ),
        bottomNavigationBar: _BottomNav(
          index: _index,
          dark: _isCamera,
          onSelect: _select,
        ),
      ),
    );
  }
}

/// Bar navigasi lima tab. Ikon kamera dibuat sebagai kotak terisi agar
/// menonjol tanpa perlu tombol mengambang, sehingga semua tab tetap sejajar.
class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.index,
    required this.dark,
    required this.onSelect,
  });

  final int index;
  final bool dark;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final selectedColor = dark ? Colors.white : AppColors.primary;
    final unselectedColor = dark ? const Color(0xFF9AA3B2) : AppColors.muted;

    return Container(
      decoration: BoxDecoration(
        color: dark ? AppColors.cameraSurface : AppColors.surface,
        border: Border(
          top: BorderSide(
            color: dark ? AppColors.cameraBorder : AppColors.border,
          ),
        ),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          height: 72,
          // Tanpa pil indikator: pilihan ditandai oleh warna ikon dan label.
          // Ini menjaga ikon kamera tetap bersih.
          indicatorColor: Colors.transparent,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontFamily: AppText.fontFamily,
              fontSize: 11,
              height: 1.2,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? selectedColor : unselectedColor,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              size: 23,
              color: selected ? selectedColor : unselectedColor,
            );
          }),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: onSelect,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Beranda',
            ),
            const NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Kamus',
            ),
            NavigationDestination(
              tooltip: 'Kamera',
              icon: _CameraNavIcon(selected: false, dark: dark),
              selectedIcon: _CameraNavIcon(selected: true, dark: dark),
              label: 'Kamera',
            ),
            const NavigationDestination(
              icon: Icon(Icons.history_rounded),
              selectedIcon: Icon(Icons.history_rounded),
              label: 'Riwayat',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Akun',
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraNavIcon extends StatelessWidget {
  const _CameraNavIcon({required this.selected, required this.dark});

  final bool selected;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final background = selected
        ? AppColors.primary
        : dark
        ? Colors.white.withValues(alpha: 0.10)
        : AppColors.primarySoft;
    final foreground = selected
        ? Colors.white
        : dark
        ? AppColors.primaryOnDark
        : AppColors.primary;

    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(11),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.photo_camera_rounded,
        size: 19,
        color: foreground,
      ),
    );
  }
}
