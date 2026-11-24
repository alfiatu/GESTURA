import 'package:flutter/material.dart';

import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'word_detail_screen.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kosakata Favorit')),
      body: ListenableBuilder(
        listenable: AppData.instance,
        builder: (context, _) {
          final items = AppData.instance.favorites;

          if (items.isEmpty) {
            return const Center(
              child: EmptyState(
                icon: Icons.favorite_border_rounded,
                title: 'Belum ada favorit',
                message:
                    'Buka detail kosakata lalu tekan ikon hati untuk '
                    'menyimpannya di sini.',
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xl,
            ),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, i) {
              final word = items[i];
              return AppCard(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  AppSpacing.sm,
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WordDetailScreen(word: word),
                  ),
                ),
                child: Row(
                  children: [
                    const IconBadge(
                      Icons.favorite_rounded,
                      size: 40,
                      radius: 12,
                      background: AppColors.dangerSoft,
                      foreground: AppColors.danger,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(word.word, style: AppText.bodyStrong),
                          const SizedBox(height: 2),
                          Text(word.category, style: AppText.caption),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hapus dari favorit',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.muted,
                      ),
                      onPressed: () =>
                          AppData.instance.toggleFavorite(word.id),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
