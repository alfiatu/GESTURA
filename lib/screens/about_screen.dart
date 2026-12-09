import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';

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
                'Kamus dan Teks ke Isyarat menampilkan arti, panduan teks, '
                'serta gambar isyarat yang dikelola oleh Admin. Fitur Isyarat '
                'ke Teks saat ini memakai deteksi titik tangan di perangkat '
                'dan disiapkan untuk integrasi OpenCV open-source (input dan '
                'pelatihan data gerakan khusus Admin).',
                style: AppText.body.copyWith(
                  fontSize: 13.5,
                  color: AppPalette.of(context).muted,
                ),
              ),
            ),
          ),
          if (AppConfig.demoMode && !AppData.instance.isRemote) ...[
            const SizedBox(height: AppSpacing.md),
            const InfoBanner(
              tone: InfoTone.warning,
              icon: Icons.science_outlined,
              title: 'Mode pratinjau lokal',
              message:
                  'Saat berjalan tanpa Firebase (mis. di desktop), akun hanya '
                  'tersimpan sementara di memori. Di Android, akun dan kamus '
                  'memakai Firebase.',
            ),
          ],
          const SizedBox(height: AppSpacing.xxl),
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
