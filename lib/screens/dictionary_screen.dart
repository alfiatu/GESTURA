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
  String _query = '';
  String _category = _all;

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
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari kosakata...',
                    prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted),
                  ),
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final selected = filters[i] == _category;
                    return ChoiceChip(
                      label: Text(filters[i]),
                      selected: selected,
                      showCheckmark: false,
                      selectedColor: AppColors.teal,
                      backgroundColor: AppColors.tealLight,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : AppColors.tealDark,
                      ),
                      onSelected: (_) => setState(() => _category = filters[i]),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Text('Kosakata tidak ditemukan.',
                            style: TextStyle(color: AppColors.muted)),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final w = items[i];
                          return AppCard(
                            padding: const EdgeInsets.all(12),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => WordDetailScreen(word: w),
                              ),
                            ),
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
                                const Icon(Icons.chevron_right_rounded,
                                    color: AppColors.muted),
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
