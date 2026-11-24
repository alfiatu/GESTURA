import 'package:flutter/material.dart';

import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus semua riwayat?'),
        content: const Text(
          'Semua hasil terjemahan yang tersimpan akan dihapus.',
        ),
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
    if (ok == true) AppData.instance.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppData.instance,
      builder: (context, _) {
        final items = AppData.instance.history;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Riwayat'),
            actions: [
              if (items.isNotEmpty)
                TextButton(
                  onPressed: () => _confirmClear(context),
                  child: const Text('Hapus semua'),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: items.isEmpty
              ? const Center(
                  child: EmptyState(
                    icon: Icons.history_rounded,
                    title: 'Belum ada riwayat',
                    message:
                        'Hasil terjemahan dari kamera akan muncul di sini. '
                        'Untuk tamu, riwayat hanya bertahan selama aplikasi '
                        'terbuka.',
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          AppSpacing.sm,
                          AppSpacing.screen,
                          AppSpacing.sm,
                        ),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) =>
                            _HistoryTile(entry: items[i]),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        AppSpacing.xs,
                        AppSpacing.screen,
                        AppSpacing.md,
                      ),
                      child: Text(
                        'Geser ke kiri untuk menghapus satu item',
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

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: AppColors.danger,
        ),
      ),
      onDismissed: (_) {
        AppData.instance.removeHistory(entry.id);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Riwayat dihapus')));
      },
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            const RingThumb(),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.word, style: AppText.bodyStrong),
                  const SizedBox(height: 2),
                  Text(
                    formatDateTime(entry.time, separator: ' · '),
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            TagPill(
              '${entry.confidence}%',
              background: AppColors.primarySoft,
              foreground: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}
