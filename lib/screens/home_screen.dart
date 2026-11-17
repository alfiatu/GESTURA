import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'profile_screen.dart';
import 'text_to_sign_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSelectTab});

  /// Dipanggil untuk pindah tab: 1 = Kamus, 2 = Riwayat, 3 = Tentang.
  final ValueChanged<int> onSelectTab;

  void _push(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: SingleChildScrollView(
        child: Column(
          children: [
            // Header teal
            Container(
              width: double.infinity,
              color: AppColors.teal,
              padding: EdgeInsets.fromLTRB(20, top + 28, 20, 72),
              child: const Column(
                children: [
                  LogoBadge(size: 80),
                  SizedBox(height: 14),
                  Text(
                    'Gestura',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Terjemahkan gerakan tangan menjadi teks',
                    style: TextStyle(color: Color(0xFFD6ECEE), fontSize: 13),
                  ),
                ],
              ),
            ),

            // Konten yang naik menimpa header
            Transform.translate(
              offset: const Offset(0, -44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    _StartCard(
                      onTap: () => _push(context, const CameraScreen()),
                    ),
                    const SizedBox(height: 16),
                    GridView.count(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.5,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _MenuTile(
                          icon: Icons.menu_book_rounded,
                          label: 'Kamus Bisindo',
                          onTap: () => onSelectTab(1),
                        ),
                        _MenuTile(
                          icon: Icons.translate_rounded,
                          label: 'Teks ke Isyarat',
                          onTap: () => _push(context, const TextToSignScreen()),
                        ),
                        _MenuTile(
                          icon: Icons.history_rounded,
                          label: 'Riwayat',
                          onTap: () => onSelectTab(2),
                        ),
                        _MenuTile(
                          icon: Icons.person_outline_rounded,
                          label: 'Profil & Akun',
                          onTap: () => _push(context, const ProfileScreen()),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SizedBox(
                      width: double.infinity,
                      child: AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tentang Bisindo',
                              style: TextStyle(
                                color: AppColors.teal,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'BISINDO berbeda dengan SIBI dan tumbuh alami di komunitas Tuli Indonesia.',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StartCard extends StatelessWidget {
  const _StartCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: const Color(0x330B5B63),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.orange,
                ),
                child: const Icon(Icons.photo_camera_rounded,
                    color: AppColors.tealDark, size: 28),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mulai Menerjemahkan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Arahkan kamera ke tangan untuk mulai menerjemahkan',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.tealLight,
            ),
            child: Icon(icon, color: AppColors.tealDark, size: 22),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
