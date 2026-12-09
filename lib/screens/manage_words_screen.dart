import 'package:flutter/material.dart';

import '../core/auth/auth_service.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'word_form_screen.dart';

class ManageWordsScreen extends StatefulWidget {
  const ManageWordsScreen({super.key});

  @override
  State<ManageWordsScreen> createState() => _ManageWordsScreenState();
}

class _ManageWordsScreenState extends State<ManageWordsScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openForm([Word? word]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => WordFormScreen(word: word)),
    );
  }

  Future<void> _confirmDelete(Word w) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kosakata?'),
        content: Text('"${w.word}" akan dihapus dari kamus.'),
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
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AppData.instance.deleteWord(w.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('"${w.word}" dihapus.')));
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              error is AppDataException
                  ? error.message
                  : 'Gagal menghapus kosakata.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([AppData.instance, authRepository]),
      builder: (context, _) {
        if (!authRepository.currentUser.isAdmin) {
          return Scaffold(
            appBar: AppBar(title: const Text('Kelola Kosakata')),
            body: const Center(
              child: EmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'Akses ditolak',
                message: 'Hanya admin yang boleh mengelola kosakata dan gerakan kamus.',
              ),
            ),
          );
        }

        final q = _query.trim().toLowerCase();
        final items = AppData.instance.searchWords(q);

        return Scaffold(
          appBar: AppBar(title: const Text('Kelola Kosakata')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openForm(),
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text(
              'Tambah',
              style: TextStyle(
                fontFamily: AppText.fontFamily,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.sm,
                  AppSpacing.screen,
                  AppSpacing.md,
                ),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Cari kosakata atau gerakan...',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: p.muted,
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: p.muted,
                            ),
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  0,
                  AppSpacing.screen,
                  AppSpacing.sm,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${items.length} entri',
                    style: AppText.overline.copyWith(color: p.muted),
                  ),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const EmptyState(
                        icon: Icons.menu_book_outlined,
                        title: 'Belum ada kosakata',
                        message:
                            'Tekan tombol Tambah untuk membuat entri kamus '
                            'pertama.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          0,
                          AppSpacing.screen,
                          96,
                        ),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final w = items[i];
                          return AppCard(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: [
                                RingThumb(
                                  label: wordMonogram(w.word),
                                  imageUrl: w.imageUrl,
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(w.word, style: AppText.bodyStrong),
                                      const SizedBox(height: 2),
                                      Text(
                                        w.category,
                                        style: AppText.caption.copyWith(
                                          color: p.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                _RoundAction(
                                  icon: Icons.edit_outlined,
                                  color: p.primary,
                                  background: p.primarySoft,
                                  tooltip: 'Ubah',
                                  onTap: () => _openForm(w),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                _RoundAction(
                                  icon: Icons.delete_outline_rounded,
                                  color: p.dangerInk,
                                  background: p.dangerSoft,
                                  tooltip: 'Hapus',
                                  onTap: () => _confirmDelete(w),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.color,
    required this.background,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Ink(
          width: 36,
          height: 36,
          decoration: BoxDecoration(shape: BoxShape.circle, color: background),
          child: Center(child: Icon(icon, size: 18, color: color)),
        ),
      ),
    );
  }
}
