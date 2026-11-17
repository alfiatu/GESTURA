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
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 8),
          const Center(
            child: LogoBadge(
              size: 96,
              background: AppColors.tealLight,
              foreground: AppColors.teal,
            ),
          ),
          const SizedBox(height: 14),
          const Center(
            child: Text(
              AppConfig.appName,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.tealDark,
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Center(
            child: Text(
              'Versi ${AppConfig.version} (${AppConfig.buildLabel})',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ),
          const SizedBox(height: 20),
          const AppCard(
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardTitle('Deskripsi'),
                SizedBox(height: 8),
                Text(
                  'Gestura menerjemahkan ejaan jari Bisindo dari kamera menjadi '
                  'teks, dan menampilkan referensi isyarat dari teks. Dilengkapi '
                  'kamus, riwayat terjemahan, dan profil pengguna.',
                  style: TextStyle(fontSize: 14, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const AppCard(
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardTitle('Pengembang'),
                SizedBox(height: 8),
                Text('Alfiatu Nurfaizah  (240605110052)',
                    style: TextStyle(fontSize: 14, height: 1.6)),
                Text('Ghizaratul Aisyah  (240605110046)',
                    style: TextStyle(fontSize: 14, height: 1.6)),
                SizedBox(height: 4),
                Text(
                  AppConfig.developerLine,
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const AppCard(
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardTitle('Catatan versi'),
                SizedBox(height: 8),
                Text(
                  'MediaPipe hanya mendeteksi titik tangan; pengenalan huruf '
                  'masih memakai sampel lokal di perangkat. Huruf dinamis '
                  'seperti J dan Z belum dikenali dengan baik. Hasil akurasi '
                  'perlu diuji dengan pengguna Tuli.',
                  style: TextStyle(fontSize: 13, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
            child: const Text('Profil & Akun'),
          ),
          const SizedBox(height: 14),
          const Center(
            child: Text(
              'Mobile Programming - 2026',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: AppColors.teal,
      ),
    );
  }
}
