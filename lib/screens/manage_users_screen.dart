import 'package:flutter/material.dart';

import '../core/auth/auth_repository.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../core/auth/user_directory.dart';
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

    if (action == _UserAction.remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Hapus pengguna?'),
          content: Text(
            'Akun ${target.name} (${target.email}) akan dihapus dari perangkat ini.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus'),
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
              _UserAction.remove => 'Akun ${target.name} dihapus.',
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
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Halaman ini hanya untuk akun admin.',
                  style: TextStyle(color: AppColors.muted),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        final directory = _directory;
        if (directory == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Kelola Pengguna')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Backend autentikasi saat ini belum mendukung pengelolaan '
                  'pengguna. Fitur ini aktif setelah Firebase terpasang.',
                  style: TextStyle(color: AppColors.muted, height: 1.5),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        final users = directory.users;

        return Scaffold(
          appBar: AppBar(title: const Text('Kelola Pengguna')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${users.length} akun tersimpan di perangkat ini. '
                        'Member dapat memakai favorit; admin dapat mengelola '
                        'kosakata dan pengguna.',
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (final user in users) ...[
                _UserCard(
                  user: user,
                  isMe: user.id == me.id,
                  onAction: (action) =>
                      _runAction(context, directory, user, action),
                ),
                const SizedBox(height: 10),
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
    required this.onAction,
  });

  final AuthUser user;
  final bool isMe;
  final ValueChanged<_UserAction> onAction;

  @override
  Widget build(BuildContext context) {
    final isAdmin = user.isAdmin;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isAdmin ? AppColors.primary : AppColors.primaryEdge,
            ),
            alignment: Alignment.center,
            child: Text(
              user.initials,
              style: TextStyle(
                color: isAdmin ? Colors.white : AppColors.primaryDeep,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      const TagPill('Kamu', background: AppColors.primarySoft,
                          foreground: AppColors.primaryDeep),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                TagPill(
                  user.role.label,
                  background: isAdmin ? AppColors.accent : AppColors.primaryEdge,
                  foreground: AppColors.primaryDeep,
                ),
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
                child: const Text(
                  'Hapus akun',
                  style: TextStyle(color: AppColors.danger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
