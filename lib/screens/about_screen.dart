import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Aplikasi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        children: [
          const SizedBox(height: AppSpacing.sm),
          const Center(child: LogoBadge(size: 88)),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(AppConfig.appName, style: AppText.title),
          ),
          const SizedBox(height: 2),
          Center(
            child: Text(
              'Versi ${AppConfig.version} (${AppConfig.buildLabel})',
              style: AppText.caption,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: _Section(
              title: 'Deskripsi',
              child: Text(
                'Gestura menerjemahkan ejaan jari Bisindo dari kamera menjadi '
                'teks, dan menampilkan referensi isyarat dari teks. Dilengkapi '
                'kamus, riwayat terjemahan, dan profil pengguna.',
                style: AppText.body.copyWith(fontSize: 14),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: _Section(
              title: 'Pengembang',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Alfiatu Nurfaizah  (240605110052)',
                    style: AppText.body.copyWith(fontSize: 14),
                  ),
                  Text(
                    'Ghizaratul Aisyah  (240605110046)',
                    style: AppText.body.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(AppConfig.developerLine, style: AppText.caption),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: _Section(
              title: 'Catatan versi',
              child: Text(
                'MediaPipe hanya mendeteksi titik tangan; pengenalan huruf '
                'masih memakai sampel lokal di perangkat. Huruf dinamis seperti '
                'J dan Z belum dikenali dengan baik. Hasil akurasi perlu diuji '
                'dengan pengguna Tuli.',
                style: AppText.body.copyWith(
                  fontSize: 13,
                  color: AppColors.muted,
                ),
              ),
            ),
          ),
          if (AppConfig.demoMode) ...[
            const SizedBox(height: AppSpacing.md),
            const InfoBanner(
              tone: InfoTone.warning,
              icon: Icons.science_outlined,
              title: 'Mode pengembangan',
              message:
                  'Akun dan data hanya tersimpan di memori perangkat dan '
                  'hilang saat aplikasi ditutup.',
            ),
          ],
          const SizedBox(height: AppSpacing.xxl),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
            icon: const Icon(Icons.person_outline_rounded, size: 18),
            label: const Text('Profil & Akun'),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Center(
            child: Text('Mobile Programming · 2026', style: AppText.caption),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title.toUpperCase(), style: AppText.overline),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}
