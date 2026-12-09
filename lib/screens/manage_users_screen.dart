import 'package:flutter/material.dart';

import '../core/auth/auth_repository.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../core/auth/user_directory.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';

enum _UserAction { makeAdmin, makeMember, remove }

/// Daftar akun yang terdaftar, dengan aksi ubah peran dan hapus.
///
/// Hanya bisa diakses admin; backend yang belum menyediakan [UserDirectory]
/// menampilkan penjelasan alih-alih daftar kosong yang membingungkan.
class ManageUsersScreen extends StatelessWidget {
  const ManageUsersScreen({super.key});

  UserDirectory? get _directory =>
      authRepository is UserDirectory ? authRepository as UserDirectory : null;

  Future<void> _runAction(
    BuildContext context,
    UserDirectory directory,
    AuthUser target,
    _UserAction action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final me = authRepository.currentUser;

    final permanent = directory.supportsPermanentDeletion;

    if (action == _UserAction.remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(permanent ? 'Hapus pengguna?' : 'Nonaktifkan pengguna?'),
          content: Text(
            permanent
                ? 'Akun ${target.name} (${target.email}) akan dihapus dari perangkat ini.'
                : 'Akun ${target.name} (${target.email}) akan dinonaktifkan dan tidak bisa masuk lagi.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: Text(permanent ? 'Hapus' : 'Nonaktifkan'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    if (!context.mounted) return;

    if (target.id == me.id && action != _UserAction.remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Ubah peran sendiri?'),
          content: const Text(
            'Kamu akan kehilangan akses ke panel admin dan kembali menjadi '
            'member.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      switch (action) {
        case _UserAction.makeAdmin:
          await directory.updateRole(target.id, UserRole.admin);
        case _UserAction.makeMember:
          await directory.updateRole(target.id, UserRole.member);
        case _UserAction.remove:
          await directory.removeUser(target.id);
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(switch (action) {
              _UserAction.makeAdmin => '${target.name} sekarang admin.',
              _UserAction.makeMember => '${target.name} sekarang member.',
              _UserAction.remove => permanent
                  ? 'Akun ${target.name} dihapus.'
                  : 'Akun ${target.name} dinonaktifkan.',
            }),
          ),
        );
    } on AuthException catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authRepository,
      builder: (context, _) {
        final me = authRepository.currentUser;

        if (!me.isAdmin) {
          return Scaffold(
            appBar: AppBar(title: const Text('Kelola Pengguna')),
            body: const Center(
              child: EmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'Akses ditolak',
                message: 'Halaman ini hanya untuk akun admin.',
              ),
            ),
          );
        }

        final directory = _directory;
        if (directory == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Kelola Pengguna')),
            body: const Center(
              child: EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Belum tersedia',
                message:
                    'Backend autentikasi saat ini belum mendukung pengelolaan '
                    'pengguna. Fitur ini aktif setelah Firebase terpasang.',
              ),
            ),
          );
        }

        final users = directory.users;

        return Scaffold(
          appBar: AppBar(title: const Text('Kelola Pengguna')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xl,
            ),
            children: [
              InfoBanner(
                message: AppData.instance.isRemote
                    ? '${users.length} akun aktif terdaftar di server. Member '
                          'dapat menyinkronkan favorit dan riwayat; admin dapat '
                          'mengelola kosakata dan pengguna.'
                    : '${users.length} akun tersimpan di perangkat ini. Member '
                          'dapat memakai favorit; admin dapat mengelola '
                          'kosakata dan pengguna.',
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final user in users) ...[
                _UserCard(
                  user: user,
                  isMe: user.id == me.id,
                  permanentDeletion: directory.supportsPermanentDeletion,
                  onAction: (action) =>
                      _runAction(context, directory, user, action),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.isMe,
    required this.permanentDeletion,
    required this.onAction,
  });

  final AuthUser user;
  final bool isMe;
  final bool permanentDeletion;
  final ValueChanged<_UserAction> onAction;

  @override
  Widget build(BuildContext context) {
    final isAdmin = user.isAdmin;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isAdmin ? AppColors.primary : AppColors.primarySoft,
            ),
            alignment: Alignment.center,
            child: Text(
              user.initials,
              style: TextStyle(
                fontFamily: AppText.fontFamily,
                color: isAdmin ? Colors.white : AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        style: AppText.bodyStrong,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      const TagPill.neutral('Kamu'),
                    ],
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  user.email,
                  style: AppText.caption,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                if (isAdmin)
                  const TagPill('Admin', background: AppColors.primarySoft,
                      foreground: AppColors.primary)
                else
                  const TagPill.neutral('Member'),
              ],
            ),
          ),
          PopupMenuButton<_UserAction>(
            tooltip: 'Aksi untuk ${user.name}',
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.muted),
            onSelected: onAction,
            itemBuilder: (context) => [
              if (!isAdmin)
                const PopupMenuItem(
                  value: _UserAction.makeAdmin,
                  child: Text('Jadikan admin'),
                ),
              if (isAdmin)
                const PopupMenuItem(
                  value: _UserAction.makeMember,
                  child: Text('Jadikan member'),
                ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: _UserAction.remove,
                enabled: !isMe,
                child: Text(
                  permanentDeletion ? 'Hapus akun' : 'Nonaktifkan akun',
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
