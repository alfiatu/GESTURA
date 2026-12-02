import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../theme.dart';
import '../widgets.dart';
import 'about_screen.dart';
import 'admin_screen.dart';
import 'favorites_screen.dart';
import 'login_screen.dart';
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

  Future<void> _signOut(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await authRepository.signOut();
    if (!context.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Kamu sekarang sebagai tamu.')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authRepository,
      builder: (context, _) {
        final user = authRepository.currentUser;

        return Scaffold(
          appBar: AppBar(title: const Text('Akun')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xxl,
            ),
            children: [
              _IdentityCard(user: user),
              const SizedBox(height: AppSpacing.xl),
              if (user.isGuest)
                const _GuestActions()
              else ...[
                const SectionHeader('Akun'),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        leading: const IconBadge(
                          Icons.favorite_border_rounded,
                          size: 38,
                          radius: 12,
                          background: AppColors.dangerSoft,
                          foreground: AppColors.danger,
                        ),
                        title: const Text('Kosakata favorit'),
                        subtitle: const Text(
                          'Kata yang kamu tandai untuk dipelajari lagi',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openFavorites(context),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        leading: const IconBadge(
                          Icons.logout_rounded,
                          size: 38,
                          radius: 12,
                          background: AppColors.bg,
                          foreground: AppColors.muted,
                        ),
                        title: const Text('Keluar'),
                        subtitle: const Text('Akhiri sesi di perangkat ini'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _signOut(context),
                      ),
                    ],
                  ),
                ),
              ],
              if (user.isAdmin) ...[
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader('Panel Admin'),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    leading: const IconBadge(
                      Icons.admin_panel_settings_rounded,
                      size: 38,
                      radius: 12,
                    ),
                    title: const Text('Buka Panel Admin'),
                    subtitle: const Text(
                      'Kelola kosakata, pengguna, dan status sistem',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AdminScreen()),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader('Lainnya'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  leading: const IconBadge(
                    Icons.info_outline_rounded,
                    size: 38,
                    radius: 12,
                    background: AppColors.bg,
                    foreground: AppColors.muted,
                  ),
                  title: const Text('Tentang aplikasi'),
                  subtitle: const Text(
                    'Deskripsi, pengembang, dan catatan versi',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  ),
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

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final AuthUser user;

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
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.16),
            ),
            alignment: Alignment.center,
            child: user.isGuest
                ? const Icon(
                    Icons.person_outline_rounded,
                    size: 30,
                    color: Colors.white,
                  )
                : Text(
                    user.initials,
                    style: const TextStyle(
                      fontFamily: AppText.fontFamily,
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (user.email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    style: const TextStyle(
                      fontFamily: AppText.fontFamily,
                      fontSize: 12,
                      color: Color(0xCCFFFFFF),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (user.isGuest) ...[
                  const SizedBox(height: 2),
                  const Text(
                    'Belum masuk ke akun',
                    style: TextStyle(
                      fontFamily: AppText.fontFamily,
                      fontSize: 12,
                      color: Color(0xCCFFFFFF),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                if (!user.isGuest)
                  TagPill(
                    user.role.label,
                    background: Colors.white.withValues(alpha: 0.18),
                    foreground: Colors.white,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestActions extends StatelessWidget {
  const _GuestActions();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const InfoBanner(
          icon: Icons.person_outline_rounded,
          title: 'Kamu memakai Gestura sebagai tamu',
          message:
              'Penerjemah dan kamus tetap bisa dipakai. Riwayat hanya '
              'tersimpan selama aplikasi terbuka, dan favorit butuh akun '
              'member.',
        ),
        const SizedBox(height: AppSpacing.lg),
        ElevatedButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          ),
          child: const Text('Masuk'),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const RegisterScreen()),
          ),
          child: const Text('Buat akun'),
        ),
      ],
    );
  }
}
