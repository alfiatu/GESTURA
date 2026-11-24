import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../core/auth/user_directory.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'manage_users_screen.dart';
import 'manage_words_screen.dart';

/// Dasbor admin: ringkasan data, pintu masuk pengelolaan kosakata dan
/// pengguna, serta status sistem.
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

  void _showSystemInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Status sistem'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InfoRow(
              'Deteksi tangan',
              'MediaPipe Hand Landmarker, di perangkat',
            ),
            _InfoRow(
              'Pengenalan huruf',
              'Sampel lokal (nearest neighbour)',
            ),
            _InfoRow('Model BISINDO terlatih', 'Belum terpasang'),
            _InfoRow('Penyimpanan kosakata', 'Memori aplikasi'),
            _InfoRow('Autentikasi', 'Lokal, belum Firebase'),
            _InfoRow('Peran pengguna', 'Lokal, belum Firestore'),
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
            padding: const EdgeInsets.all(16),
            children: [
              _AdminHeader(admin: user),
              if (AppConfig.demoMode) ...const [
                SizedBox(height: 12),
                _DemoNotice(),
              ],
              const SizedBox(height: 16),
              const _SectionLabel('RINGKASAN'),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      icon: Icons.menu_book_rounded,
                      label: 'Kosakata',
                      value: '${words.length}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: Icons.category_outlined,
                      label: 'Kategori',
                      value: '${AppData.categories.length}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: Icons.group_outlined,
                      label: 'Pengguna',
                      value: directory == null
                          ? '—'
                          : '${directory.users.length}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const _SectionLabel('MANAJEMEN'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _MenuTile(
                      icon: Icons.library_books_outlined,
                      title: 'Kelola kosakata',
                      subtitle:
                          'Tambah, ubah, dan hapus entri kamus (${words.length} entri)',
                      onTap: () => _open(context, const ManageWordsScreen()),
                    ),
                    const Divider(height: 1, color: AppColors.border),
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
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const _SectionLabel('SISTEM'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: _MenuTile(
                  icon: Icons.memory_rounded,
                  title: 'Status model & data',
                  subtitle: 'MediaPipe aktif · model BISINDO belum terpasang',
                  onTap: () => _showSystemInfo(context),
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  '${AppConfig.appName} ${AppConfig.version} '
                  '(${AppConfig.buildLabel})',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
              ),
              const SizedBox(height: 8),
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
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
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Panel Administrator',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  admin.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (admin.email.isNotEmpty)
                  Text(
                    admin.email,
                    style: const TextStyle(
                      color: Color(0xFFCBE7EA),
                      fontSize: 11,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TagPill(
            admin.role.label,
            background: AppColors.accent,
            foreground: AppColors.primaryDeep,
          ),
        ],
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF6D6A8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFFB4741C),
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Mode pengembangan: akun admin dan seluruh data hanya tersimpan '
              'di memori perangkat dan hilang saat aplikasi ditutup. Peran '
              'admin akan diambil dari Firestore setelah Firebase terpasang.',
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: Color(0xFF7A4E10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
      ),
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
    final enabled = onTap != null;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      enabled: enabled,
      leading: Icon(
        icon,
        color: enabled ? AppColors.primary : AppColors.muted,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: enabled ? AppColors.ink : AppColors.muted,
        ),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(value, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.muted,
          letterSpacing: 0.8,
        ),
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
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 54,
                color: AppColors.muted,
              ),
              const SizedBox(height: 12),
              const Text(
                'Akses ditolak',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              const SizedBox(height: 6),
              const Text(
                'Halaman ini hanya untuk akun dengan peran admin.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.maybePop(context),
                child: const Text('Kembali'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
