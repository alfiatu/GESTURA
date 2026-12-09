import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../core/auth/user_directory.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'community_form_screen.dart';
import 'manage_users_screen.dart';
import 'manage_words_screen.dart';

/// Dasbor admin: ringkasan data, pengelolaan kosakata dan pengguna, serta
/// status sistem.
///
/// Halaman ini tidak menyimpan logika bisnis apa pun; semua aksi diarahkan ke
/// [AppData] atau [UserDirectory]. Akses dijaga oleh peran pengguna aktif,
/// sehingga keluar dari akun admin langsung menutup halaman ini.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  UserDirectory? get _directory =>
      authRepository is UserDirectory ? authRepository as UserDirectory : null;

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _seedWords(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sinkronkan kata bergambar?'),
        content: const Text(
          '26 huruf dan 19 kata umum bergambar akan disinkronkan ke kamus, '
          'dan kosakata bawaan lama tanpa foto akan dibersihkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Muat'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final added = await AppData.instance.seedWords();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              added == 0
                  ? 'Semua kata bawaan sudah ada di kamus.'
                  : '$added kata bawaan ditambahkan.',
            ),
          ),
        );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              error is AppDataException
                  ? error.message
                  : 'Gagal memuat kata bawaan.',
            ),
          ),
        );
    }
  }

  void _showSystemInfo(BuildContext context) {
    final remote = AppData.instance.isRemote;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Status sistem'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _InfoRow(
              'Isyarat ke Teks',
              AppConfig.visionPipelineLabel,
            ),
            const _InfoRow(
              'Teks ke Isyarat & Kamus',
              'Teks & gambar isyarat (tanpa video)',
            ),
            const _InfoRow(
              'Hak input & perubahan',
              'Khusus Admin (kosakata, gambar, sampel gerakan, info komunitas)',
            ),
            _InfoRow(
              'Penyimpanan kosakata',
              remote ? 'Cloud Firestore' : 'Memori aplikasi (pratinjau)',
            ),
            _InfoRow(
              'Autentikasi',
              remote ? 'Firebase Auth' : 'Lokal (pratinjau)',
            ),
            _InfoRow(
              'Peran pengguna',
              remote ? 'Firestore' : 'Lokal (pratinjau)',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([authRepository, AppData.instance]),
      builder: (context, _) {
        final user = authRepository.currentUser;
        if (!user.isAdmin) return const _AccessDenied();

        final directory = _directory;
        final words = AppData.instance.words;

        return Scaffold(
          appBar: AppBar(title: const Text('Panel Admin')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xxl,
            ),
            children: [
              _AdminHeader(admin: user),
              if (AppConfig.demoMode && !AppData.instance.isRemote) ...[
                const SizedBox(height: AppSpacing.md),
                const InfoBanner(
                  tone: InfoTone.warning,
                  icon: Icons.science_outlined,
                  title: 'Pratinjau lokal',
                  message:
                      'Di Windows, akun dan data hanya tersimpan di memori '
                      'dan hilang saat aplikasi ditutup. Di Android semua data '
                      'memakai Firebase.',
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader('Ringkasan'),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: StatTile(
                      icon: Icons.menu_book_rounded,
                      label: 'Kosakata',
                      value: '${words.length}',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: StatTile(
                      icon: Icons.category_outlined,
                      label: 'Kategori',
                      value: '${AppData.categories.length}',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: StatTile(
                      icon: Icons.group_outlined,
                      label: 'Pengguna',
                      value: directory == null ? '—' : '${directory.users.length}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader('Sebaran kosakata'),
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: _CategoryChart(words: words),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader('Manajemen'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _MenuTile(
                      icon: Icons.library_books_outlined,
                      title: 'Kelola kosakata & gerakan',
                      subtitle:
                          'Tambah, ubah, dan hapus entri kamus '
                          '(${words.length} entri)',
                      onTap: () => _open(context, const ManageWordsScreen()),
                    ),
                    const Divider(height: 1),
                    _MenuTile(
                      icon: Icons.tune_rounded,
                      title: 'Latih sampel huruf (Kamera)',
                      subtitle: 'Rekam & kelola sampel deteksi huruf A–Z',
                      onTap: () => _open(
                        context,
                        const CameraScreen(startInTrainingMode: true),
                      ),
                    ),
                    const Divider(height: 1),
                    _MenuTile(
                      icon: Icons.campaign_outlined,
                      title: 'Tambah info komunitas Tuli',
                      subtitle: 'Publikasikan berita atau kegiatan di Beranda',
                      onTap: () => _open(context, const CommunityFormScreen()),
                    ),
                    const Divider(height: 1),
                    _MenuTile(
                      icon: Icons.manage_accounts_outlined,
                      title: 'Kelola pengguna',
                      subtitle: directory == null
                          ? 'Belum tersedia untuk backend ini'
                          : '${directory.users.length} akun terdaftar',
                      onTap: directory == null
                          ? null
                          : () => _open(context, const ManageUsersScreen()),
                    ),
                    const Divider(height: 1),
                    _MenuTile(
                      icon: Icons.download_done_rounded,
                      title: 'Muat kata bawaan',
                      subtitle: '26 huruf + 40 kata · aman diulang',
                      onTap: () => _seedWords(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader('Sistem'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: _MenuTile(
                  icon: Icons.memory_rounded,
                  title: 'Status model & data',
                  subtitle: 'Kamus gambar · siap integrasi OpenCV open-source',
                  onTap: () => _showSystemInfo(context),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Center(
                child: Text(
                  '${AppConfig.appName} ${AppConfig.version} '
                  '(${AppConfig.buildLabel})',
                  style: AppText.caption,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminHeader extends StatelessWidget {
  const _AdminHeader({required this.admin});

  final AuthUser admin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDeep],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.16),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.admin_panel_settings_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Panel Administrator',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  admin.name,
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Color(0xE6FFFFFF),
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (admin.email.isNotEmpty)
                  Text(
                    admin.email,
                    style: const TextStyle(
                      fontFamily: AppText.fontFamily,
                      color: Color(0xB3FFFFFF),
                      fontSize: 11,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TagPill(
            admin.role.label,
            background: Colors.white.withValues(alpha: 0.18),
            foreground: Colors.white,
          ),
        ],
      ),
    );
  }
}

/// Grafik batang sederhana tanpa dependensi: jumlah entri per kategori.
class _CategoryChart extends StatelessWidget {
  const _CategoryChart({required this.words});

  final List<Word> words;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final counts = <String, int>{
      for (final category in AppData.categories)
        category: words.where((w) => w.category == category).length,
    };
    final highest = counts.values.fold<int>(
      0,
      (a, b) => a > b ? a : b,
    );
    final max = highest == 0 ? 1 : highest;

    return Column(
      children: [
        for (final entry in counts.entries) ...[
          Row(
            children: [
              SizedBox(
                width: 86,
                child: Text(
                  entry.key,
                  style: AppText.label.copyWith(color: p.muted),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: entry.value / max,
                    minHeight: 8,
                    backgroundColor: p.bg,
                    color: p.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 24,
                child: Text(
                  '${entry.value}',
                  textAlign: TextAlign.end,
                  style: AppText.label.copyWith(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (entry.key != counts.keys.last)
            const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final enabled = onTap != null;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      enabled: enabled,
      leading: IconBadge(
        icon,
        size: 38,
        radius: 12,
        background: enabled ? p.primarySoft : p.bg,
        foreground: enabled ? p.primary : p.muted,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: AppText.fontFamily,
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: enabled ? p.ink : p.muted,
        ),
      ),
      subtitle: Text(subtitle, style: AppText.caption.copyWith(color: p.muted)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AppText.overline),
          const SizedBox(height: 1),
          Text(value, style: AppText.body.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

class _AccessDenied extends StatelessWidget {
  const _AccessDenied();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Panel Admin')),
      body: Center(
        child: EmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Akses ditolak',
          message: 'Halaman ini hanya untuk akun dengan peran admin.',
          action: OutlinedButton(
            onPressed: () => Navigator.maybePop(context),
            child: const Text('Kembali'),
          ),
        ),
      ),
    );
  }
}
