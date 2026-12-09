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
/// Memakai bar navigasi pil melayang dengan tab aktif berkapsul Navy
/// sesuai gaya antarmuka modern. [CameraScreen] tetap hanya dibangun saat tab
/// kamera aktif agar kamera dan MediaPipe berhenti saat pindah tab.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _cameraIndex = 2;

  int _index = 0;

  bool get _isCamera => _index == _cameraIndex;

  int get _stackIndex => _index < _cameraIndex ? _index : _index - 1;

  void _select(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final isAppDark = Theme.of(context).brightness == Brightness.dark;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) _select(0);
      },
      child: Scaffold(
        extendBody: !_isCamera,
        body: _isCamera
            ? const CameraScreen()
            : AnnotatedRegion<SystemUiOverlayStyle>(
                value: isAppDark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark,
                child: IndexedStack(
                  index: _stackIndex,
                  children: [
                    const HomeScreen(),
                    const DictionaryScreen(),
                    HistoryScreen(
                      onOpenCamera: () => _select(_cameraIndex),
                      onOpenAccount: () => _select(4),
                    ),
                    const ProfileScreen(),
                  ],
                ),
              ),
        bottomNavigationBar: _FloatingPillNav(
          index: _index,
          dark: _isCamera || isAppDark,
          onSelect: _select,
        ),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Bar navigasi kapsul melayang dengan pil aktif berkapsul Deep Navy.
class _FloatingPillNav extends StatelessWidget {
  const _FloatingPillNav({
    required this.index,
    required this.dark,
    required this.onSelect,
  });

  final int index;
  final bool dark;
  final ValueChanged<int> onSelect;

  static const _items = <_NavItemData>[
    _NavItemData(
      label: 'Beranda',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavItemData(
      label: 'Kamus',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    _NavItemData(
      label: 'Kamera',
      icon: Icons.photo_camera_outlined,
      selectedIcon: Icons.photo_camera_rounded,
    ),
    _NavItemData(
      label: 'Riwayat',
      icon: Icons.history_rounded,
      selectedIcon: Icons.history_rounded,
    ),
    _NavItemData(
      label: 'Akun',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final barColor = dark ? AppColors.cameraSurface : p.surface;
    final activePillColor = dark ? AppColors.primaryOnDark : p.navyCard;
    final activeContentColor = dark ? AppColors.cameraBg : Colors.white;
    final inactiveColor = dark ? const Color(0xFF93A3B8) : p.muted;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: dark ? AppColors.cameraBorder : p.border,
              width: 0.9,
            ),
            boxShadow: dark
                ? null
                : [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < _items.length; i++)
                _PillNavButton(
                  item: _items[i],
                  selected: i == index,
                  activePillColor: activePillColor,
                  activeContentColor: activeContentColor,
                  inactiveColor: inactiveColor,
                  onTap: () => onSelect(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillNavButton extends StatelessWidget {
  const _PillNavButton({
    required this.item,
    required this.selected,
    required this.activePillColor,
    required this.activeContentColor,
    required this.inactiveColor,
    required this.onTap,
  });

  final _NavItemData item;
  final bool selected;
  final Color activePillColor;
  final Color activeContentColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: item.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 14 : 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: selected ? activePillColor : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 20,
                  color: selected ? activeContentColor : inactiveColor,
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontFamily: AppText.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: activeContentColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
