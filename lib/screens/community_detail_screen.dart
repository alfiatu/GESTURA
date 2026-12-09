import 'package:flutter/material.dart';

import '../core/auth/auth_service.dart';
import '../core/community/community_info.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Halaman bacaan penuh untuk satu berita atau info komunitas Tuli.
class CommunityDetailScreen extends StatelessWidget {
  const CommunityDetailScreen({super.key, required this.post});

  final CommunityPost post;

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus info ini?'),
        content: Text('"${post.title}" akan dihapus dari daftar berita.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await AppData.instance.deleteCommunityPost(post.id);
    if (!context.mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Info komunitas dihapus.')));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final canDelete = authRepository.currentUser.isAdmin &&
        AppData.instance.isCustomCommunityPost(post.id);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: p.primarySoft,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.sm,
                  AppSpacing.screen,
                  AppSpacing.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CircleIconButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          tooltip: 'Kembali',
                          onTap: () => Navigator.maybePop(context),
                        ),
                        if (canDelete)
                          CircleIconButton(
                            icon: Icons.delete_outline_rounded,
                            tooltip: 'Hapus info',
                            foreground: AppColors.danger,
                            onTap: () => _confirmDelete(context),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TagPill(
                          post.category.label,
                          background: p.navyCard,
                          foreground: Colors.white,
                        ),
                        TagPill.neutral(
                          post.region,
                          icon: Icons.location_on_outlined,
                        ),
                        Text(
                          post.dateLabel,
                          style: AppText.caption.copyWith(color: p.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      post.title,
                      style: AppText.title.copyWith(color: p.ink),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(Icons.place_outlined, size: 15, color: p.muted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            post.location,
                            style: AppText.caption.copyWith(color: p.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.lg,
              AppSpacing.screen,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < post.paragraphs.length; i++) ...[
                        if (i > 0) const SizedBox(height: AppSpacing.md),
                        Text(
                          post.paragraphs[i],
                          style: AppText.body.copyWith(
                            height: 1.65,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (post.contactHint.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  InfoBanner(
                    icon: Icons.groups_outlined,
                    title: 'Info lanjutan',
                    message: post.contactHint,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
