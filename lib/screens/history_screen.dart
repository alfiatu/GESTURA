import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/auth/auth_service.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'fullscreen_display_screen.dart';
import 'login_screen.dart';
import 'text_to_sign_screen.dart';

enum _HistoryAction { clear }

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    super.key,
    required this.onOpenCamera,
    this.onOpenAccount,
  });

  /// Dipakai tombol pada keadaan kosong untuk langsung membuka tab kamera.
  final VoidCallback onOpenCamera;
  final VoidCallback? onOpenAccount;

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
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AppData.instance.clearHistory();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Riwayat dihapus')));
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              error is AppDataException
                  ? error.message
                  : 'Gagal menghapus riwayat.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppData.instance, authRepository]),
      builder: (context, _) {
        final items = AppData.instance.history;
        final guest = authRepository.currentUser.isGuest;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Riwayat'),
            actions: [
              if (!guest && items.isNotEmpty)
                PopupMenuButton<_HistoryAction>(
                  tooltip: 'Opsi riwayat',
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (value) {
                    if (value == _HistoryAction.clear) {
                      _confirmClear(context);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _HistoryAction.clear,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.danger,
                          ),
                          SizedBox(width: AppSpacing.sm),
                          Text(
                            'Hapus semua',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          body: guest
              ? _buildGuestLocked(context)
              : items.isEmpty
              ? _buildEmpty()
              : _buildList(items: items),
        );
      },
    );
  }

  Widget _buildGuestLocked(BuildContext context) {
    return Center(
      child: EmptyState(
        icon: Icons.history_rounded,
        title: 'Riwayat Terjemahan',
        message:
            'Masuk sebagai member untuk menyimpan dan melihat kembali seluruh '
            'hasil terjemahan kameramu.',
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

  Widget _buildEmpty() {
    return Center(
      child: EmptyState(
        icon: Icons.history_rounded,
        title: 'Belum ada riwayat',
        message:
            'Hasil terjemahan dari kamera akan tersimpan di akunmu dan '
            'muncul di sini.',
        action: FilledButton.icon(
          onPressed: onOpenCamera,
          icon: const Icon(Icons.photo_camera_rounded, size: 18),
          label: const Text('Buka Kamera'),
        ),
      ),
    );
  }

  Widget _buildList({required List<HistoryEntry> items}) {
    final groups = <String, List<HistoryEntry>>{};
    for (final entry in items) {
      groups.putIfAbsent(_dayLabel(entry.time), () => []).add(entry);
    }

    final children = <Widget>[
      _Summary(items: items),
      const SizedBox(height: AppSpacing.xs),
    ];

    groups.forEach((label, entries) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
          child: Text(label.toUpperCase(), style: AppText.overline),
        ),
      );
      for (final entry in entries) {
        children
          ..add(_HistoryTile(entry: entry))
          ..add(const SizedBox(height: AppSpacing.sm));
      }
    });

    children.add(
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Text(
          'Ketuk item untuk menyalin atau perbesar; geser ke kiri untuk menghapus.',
          style: AppText.caption,
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        108,
      ),
      children: children,
    );
  }
}

/// Header ringkas: jumlah entri dan waktu terjemahan terakhir.
class _Summary extends StatelessWidget {
  const _Summary({required this.items});

  final List<HistoryEntry> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '${items.length} terjemahan',
            style: AppText.label.copyWith(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Flexible(
          child: Text(
            'Terakhir ${formatDateTime(items.first.time, separator: ' · ')}',
            style: AppText.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

String _dayLabel(DateTime time) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(time.year, time.month, time.day);
  final difference = today.difference(day).inDays;
  if (difference == 0) return 'Hari ini';
  if (difference == 1) return 'Kemarin';
  return formatDateTime(time, separator: ' ').split(' ').take(3).join(' ');
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry});
  final HistoryEntry entry;

  String get _cleanText {
    final trimmed = entry.word.trim();
    if (trimmed.toUpperCase().startsWith('HURUF ')) {
      return trimmed.substring(6).trim();
    }
    return trimmed;
  }

  void _openActions(BuildContext context) {
    final text = _cleanText;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(entry.word, style: AppText.heading),
              subtitle: Text(
                '${formatDateTime(entry.time, separator: ' · ')} · ${entry.confidence}%',
                style: AppText.caption,
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.open_in_full_rounded),
              title: const Text('Tampilkan layar penuh'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FullscreenDisplayScreen(text: text),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Salin teks'),
              onTap: () async {
                Navigator.pop(ctx);
                await Clipboard.setData(ClipboardData(text: text));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text('"$text" disalin.')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.translate_rounded),
              title: const Text('Lihat di Teks ke Isyarat'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TextToSignScreen(initialQuery: text),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }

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
      onDismissed: (_) async {
        final messenger = ScaffoldMessenger.of(context);
        try {
          await AppData.instance.removeHistory(entry.id);
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Riwayat dihapus')));
        } catch (error) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  error is AppDataException
                      ? error.message
                      : 'Gagal menghapus riwayat.',
                ),
              ),
            );
        }
      },
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        onTap: () => _openActions(context),
        child: Row(
          children: [
            RingThumb(label: wordMonogram(entry.word)),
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
