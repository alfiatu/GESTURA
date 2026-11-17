import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../theme.dart';
import '../widgets.dart';
import 'favorites_screen.dart';
import 'login_screen.dart';
import 'manage_words_screen.dart';
import 'register_screen.dart';

/// Profil pengguna aktif: tamu, member, atau admin.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _openFavorites(BuildContext context) {
    if (authRepository.currentUser.isGuest) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Masuk sebagai member untuk memakai favorit.'),
          ),
        );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FavoritesScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authRepository,
      builder: (context, _) {
        final user = authRepository.currentUser;

        return Scaffold(
          appBar: AppBar(title: const Text('Profil & Akun')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _IdentityCard(user: user),
              const SizedBox(height: 16),
              if (user.isGuest)
                _GuestActions()
              else
                AppCard(
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.favorite_border_rounded,
                          color: AppColors.teal,
                        ),
                        title: const Text('Kosakata favorit'),
                        subtitle: const Text(
                          'Kata yang kamu tandai untuk dipelajari lagi',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openFavorites(context),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.logout_rounded,
                          color: AppColors.danger,
                        ),
                        title: const Text(
                          'Keluar',
                          style: TextStyle(color: AppColors.danger),
                        ),
                        onTap: () async {
                          await authRepository.signOut();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('Kamu sekarang sebagai tamu.'),
                              ),
                            );
                        },
                      ),
                    ],
                  ),
                ),
              if (user.isAdmin) ...[
                const SizedBox(height: 16),
                const _SectionLabel('Panel Admin'),
                AppCard(
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.menu_book_rounded,
                          color: AppColors.teal,
                        ),
                        title: const Text('Kelola kosakata'),
                        subtitle: const Text(
                          'Tambah, ubah, dan hapus entri kamus',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ManageWordsScreen(),
                          ),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.group_outlined,
                          color: AppColors.muted,
                        ),
                        title: Text('Kelola pengguna'),
                        subtitle: Text(
                          'Tersedia setelah Firebase terhubung',
                          style: TextStyle(fontSize: 12),
                        ),
                        enabled: false,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Center(
                child: Text(
                  '${AppConfig.appName} ${AppConfig.version} (${AppConfig.buildLabel})',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: user.isGuest ? AppColors.tealSoft : AppColors.teal,
            ),
            alignment: Alignment.center,
            child: user.isGuest
                ? const Icon(
                    Icons.person_outline_rounded,
                    size: 32,
                    color: AppColors.tealDark,
                  )
                : Text(
                    user.initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                if (user.email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                CategoryPill(user.role.label),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kamu memakai Gestura sebagai tamu',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Penerjemah dan kamus tetap bisa dipakai. Riwayat hanya tersimpan '
                'selama aplikasi terbuka, dan favorit butuh akun member.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
            child: const Text('Masuk'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegisterScreen()),
            ),
            child: const Text('Daftar sebagai Member'),
          ),
        ),
      ],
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
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.muted,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
