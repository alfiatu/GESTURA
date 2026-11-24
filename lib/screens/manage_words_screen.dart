import 'package:flutter/material.dart';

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
  String _query = '';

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
        content: Text('"${w.word.toUpperCase()}" akan dihapus dari kamus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok == true) AppData.instance.deleteWord(w.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Kosakata')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.ink,
        elevation: 3,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 32),
      ),
      body: ListenableBuilder(
        listenable: AppData.instance,
        builder: (context, _) {
          final q = _query.trim().toLowerCase();
          final items = AppData.instance.words
              .where((w) => q.isEmpty || w.word.toLowerCase().contains(q))
              .toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari kosakata...',
                    prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted),
                  ),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Text('Belum ada kosakata.',
                            style: TextStyle(color: AppColors.muted)),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final w = items[i];
                          return AppCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                const RingThumb(),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        w.word.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        w.category,
                                        style: const TextStyle(
                                            fontSize: 12, color: AppColors.muted),
                                      ),
                                    ],
                                  ),
                                ),
                                _RoundAction(
                                  icon: Icons.edit_outlined,
                                  color: AppColors.primaryDeep,
                                  background: AppColors.primarySoft,
                                  tooltip: 'Ubah',
                                  onTap: () => _openForm(w),
                                ),
                                const SizedBox(width: 8),
                                _RoundAction(
                                  icon: Icons.delete_outline_rounded,
                                  color: AppColors.danger,
                                  background: AppColors.dangerSoft,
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
          );
        },
      ),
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
