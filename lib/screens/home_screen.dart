import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'profile_screen.dart';
import 'text_to_sign_screen.dart';

/// Beranda: identitas aplikasi, pintu masuk kamera, dan menu cepat.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSelectTab});

  /// Dipanggil untuk pindah tab: 1 = Kamus, 2 = Riwayat, 3 = Tentang.
  final ValueChanged<int> onSelectTab;

  void _push(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.md,
          AppSpacing.screen,
          96,
        ),
        children: [
          _Header(onProfile: () => _push(context, const ProfileScreen())),
          const SizedBox(height: AppSpacing.xl),
          _HeroCard(onTap: () => _push(context, const CameraScreen())),
          if (AppConfig.demoMode) ...[
            const SizedBox(height: AppSpacing.md),
            const InfoBanner(
              tone: InfoTone.warning,
              icon: Icons.science_outlined,
              title: 'Mode pengembangan',
              message:
                  'Pengenalan huruf masih memakai sampel lokal di perangkat, '
                  'bukan model BISINDO terlatih. Hasil ditandai sebagai demo.',
            ),
          ],
          const SizedBox(height: AppSpacing.xxl),
          const SectionHeader('Jelajahi'),
          // Tinggi kartu mengikuti isinya (bukan rasio tetap) supaya label
          // yang membungkus dua baris tidak overflow di layar sempit.
          _MenuRow(
            left: _MenuTile(
              icon: Icons.menu_book_rounded,
              label: 'Kamus Bisindo',
              hint: 'Huruf & kata',
              onTap: () => onSelectTab(1),
            ),
            right: _MenuTile(
              icon: Icons.translate_rounded,
              label: 'Teks ke Isyarat',
              hint: 'Ketik lalu lihat',
              onTap: () => _push(context, const TextToSignScreen()),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _MenuRow(
            left: _MenuTile(
              icon: Icons.history_rounded,
              label: 'Riwayat',
              hint: 'Hasil terjemahan',
              onTap: () => onSelectTab(2),
            ),
            right: _MenuTile(
              icon: Icons.person_outline_rounded,
              label: 'Profil & Akun',
              hint: 'Favorit & peran',
              onTap: () => _push(context, const ProfileScreen()),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          const SectionHeader('Tentang Bisindo'),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconBadge(
                  Icons.sign_language_rounded,
                  size: 40,
                  radius: 12,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'BISINDO berbeda dengan SIBI dan tumbuh alami di komunitas '
                    'Tuli Indonesia. Aplikasi ini menampilkan ejaan jari dan '
                    'kosakata sebagai referensi, bukan pengganti penerjemah '
                    'manusia.',
                    style: AppText.body.copyWith(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onProfile});

  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const LogoBadge(size: 44),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Gestura', style: AppText.title.copyWith(fontSize: 20)),
              Text(
                AppConfig.tagline,
                style: AppText.caption,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onProfile,
          tooltip: 'Profil & Akun',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            side: const BorderSide(color: AppColors.border),
            minimumSize: const Size(44, 44),
          ),
          icon: const Icon(
            Icons.person_outline_rounded,
            color: AppColors.ink,
            size: 22,
          ),
        ),
      ],
    );
  }
}

/// Kartu utama dengan gradien primer. Ini satu-satunya bidang berwarna pekat
/// di beranda, supaya perhatian langsung jatuh ke aksi menerjemahkan.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.primaryDeep],
              ),
            ),
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PENERJEMAH BISINDO',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Color(0xCCFFFFFF),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Mulai Menerjemahkan',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white,
                    fontSize: 24,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Arahkan kamera ke tangan untuk membaca ejaan jari Bisindo.',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Color(0xD9FFFFFF),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      onTap: onTap,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.photo_camera_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Buka Kamera',
                              style: TextStyle(
                                fontFamily: AppText.fontFamily,
                                color: AppColors.primary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Aksen dekoratif: lingkaran tipis, tanpa blur.
          Positioned(
            right: -36,
            top: -36,
            child: Container(
              width: 148,
              height: 148,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon, size: 38, radius: 12),
          const SizedBox(height: AppSpacing.md),
          Text(label, style: AppText.bodyStrong),
          const SizedBox(height: 1),
          Text(hint, style: AppText.caption),
        ],
      ),
    );
  }
}

/// Dua kartu menu berdampingan dengan tinggi sama, mengikuti kartu tertinggi.
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: right),
        ],
      ),
    );
  }
}
