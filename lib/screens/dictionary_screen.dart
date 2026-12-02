import 'package:flutter/material.dart';

import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'word_detail_screen.dart';

class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  static const _all = 'Semua';

  final _search = TextEditingController();
  String _query = '';
  String _category = _all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filters = [_all, ...AppData.categories];

    return Scaffold(
      appBar: AppBar(title: const Text('Kamus Bisindo')),
      body: ListenableBuilder(
        listenable: AppData.instance,
        builder: (context, _) {
          final q = _query.trim().toLowerCase();
          final items = AppData.instance.words.where((w) {
            final okCategory = _category == _all || w.category == _category;
            final okQuery = q.isEmpty || w.word.toLowerCase().contains(q);
            return okCategory && okQuery;
          }).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Cari kosakata...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.muted,
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppColors.muted,
                            ),
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                  ),
                  itemCount: filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final selected = filters[i] == _category;
                    return _FilterChip(
                      label: filters[i],
                      selected: selected,
                      onTap: () => setState(() => _category = filters[i]),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.lg,
                  AppSpacing.screen,
                  AppSpacing.sm,
                ),
                child: Text(
                  '${items.length} kosakata',
                  style: AppText.overline,
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'Kosakata tidak ditemukan',
                        message:
                            'Coba kata lain, atau ubah kategori di atas.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          0,
                          AppSpacing.screen,
                          AppSpacing.xxl,
                        ),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final w = items[i];
                          return AppCard(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => WordDetailScreen(word: w),
                              ),
                            ),
                            child: Row(
                              children: [
                                RingThumb(label: wordMonogram(w.word)),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(w.word, style: AppText.bodyStrong),
                                      const SizedBox(height: 2),
                                      Text(w.category, style: AppText.caption),
                                    ],
                                  ),
                                ),
                                if (AppData.instance.isFavorite(w.id)) ...[
                                  const Icon(
                                    Icons.favorite_rounded,
                                    size: 16,
                                    color: AppColors.danger,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                ],
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.muted,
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

/// Pil filter: terisi penuh saat aktif, bergaris saat tidak.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppText.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
