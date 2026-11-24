import 'package:flutter/material.dart';

import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class TextToSignScreen extends StatefulWidget {
  const TextToSignScreen({super.key, this.initialQuery});

  /// Jika diisi, kata ini langsung dicari saat layar dibuka.
  final String? initialQuery;

  @override
  State<TextToSignScreen> createState() => _TextToSignScreenState();
}

class _TextToSignScreenState extends State<TextToSignScreen> {
  late final TextEditingController _controller;
  String _searched = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery ?? '');
    _searched = (widget.initialQuery ?? '').trim();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search([String? text]) {
    if (text != null) _controller.text = text;
    FocusScope.of(context).unfocus();
    setState(() => _searched = _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Teks ke Isyarat')),
      body: ListenableBuilder(
        listenable: AppData.instance,
        builder: (context, _) {
          final found = _searched.isEmpty
              ? null
              : AppData.instance.findWord(_searched);

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xxl,
            ),
            children: [
              const FieldLabel('Ketik kata yang ingin dilihat gerakannya'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: const InputDecoration(
                        hintText: 'Contoh: makan',
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: _search,
                      child: const Text('Cari'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_searched.isEmpty)
                const _Hint(
                  'Masukkan kata, lalu tekan Cari untuk melihat referensi '
                  'gerakannya.',
                )
              else if (found == null)
                _Hint('Referensi gerakan untuk "$_searched" belum tersedia.')
              else
                _ResultCard(word: found, onRelated: (w) => _search(w)),
              const SizedBox(height: AppSpacing.lg),
              const InfoBanner(
                message:
                    'Catatan: ini referensi gerakan, bukan terjemahan '
                    'otomatis kalimat penuh.',
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.body.copyWith(fontSize: 13, color: AppColors.muted),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.word, required this.onRelated});
  final Word word;
  final ValueChanged<String> onRelated;

  @override
  Widget build(BuildContext context) {
    final related = AppData.instance.words
        .where((w) => w.category == word.category && w.id != word.id)
        .take(4)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MediaPlaceholder(
                caption: 'Referensi gerakan',
                height: 180,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(word.word, style: AppText.title),
              const SizedBox(height: AppSpacing.xs),
              Text(word.meaning, style: AppText.body.copyWith(fontSize: 14)),
              const SizedBox(height: AppSpacing.md),
              TagPill.neutral(word.category),
            ],
          ),
        ),
        if (related.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader('Kata terkait'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final w in related)
                ActionChip(
                  label: Text(w.word),
                  backgroundColor: AppColors.primarySoft,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  labelStyle: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                  onPressed: () => onRelated(w.word),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
