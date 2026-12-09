import 'package:flutter/material.dart';

import '../core/auth/auth_service.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'login_screen.dart';
import 'word_detail_screen.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Kosakata Favorit')),
      body: ListenableBuilder(
        listenable: Listenable.merge([AppData.instance, authRepository]),
        builder: (context, _) {
          final isGuest = authRepository.currentUser.isGuest;
          if (isGuest) {
            return Center(
              child: EmptyState(
                icon: Icons.favorite_border_rounded,
                title: 'Kosakata Favorit',
                message:
                    'Masuk sebagai member untuk menandai dan menyimpan '
                    'kosakata pilihanmu.',
                action: FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  ),
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Masuk atau Daftar'),
                ),
              ),
            );
          }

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
                    IconBadge(
                      Icons.favorite_rounded,
                      size: 40,
                      radius: 12,
                      background: p.dangerSoft,
                      foreground: p.dangerInk,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(word.word, style: AppText.bodyStrong),
                          const SizedBox(height: 2),
                          Text(
                            word.meaning.isEmpty
                                ? word.category
                                : '${word.category} · ${word.meaning}',
                            style: AppText.caption.copyWith(color: p.muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hapus dari favorit',
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: p.muted,
                      ),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await AppData.instance.toggleFavorite(word.id);
                        } catch (error) {
                          messenger
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  error is AppDataException
                                      ? error.message
                                      : 'Gagal mengubah favorit.',
                                ),
                              ),
                            );
                        }
                      },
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
