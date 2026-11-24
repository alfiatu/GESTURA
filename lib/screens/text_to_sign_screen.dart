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
          final found =
              _searched.isEmpty ? null : AppData.instance.findWord(_searched);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const FieldLabel('Ketik kata yang ingin dilihat gerakannya'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: const InputDecoration(hintText: 'Contoh: makan'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _search,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(76, 52),
                    ),
                    child: const Text('Cari'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_searched.isEmpty)
                const _Hint('Masukkan kata, lalu tekan Cari untuk melihat referensi gerakannya.')
              else if (found == null)
                _Hint('Referensi gerakan untuk "$_searched" belum tersedia.')
              else
                _ResultCard(word: found, onRelated: (w) => _search(w)),
              const SizedBox(height: 16),
              const Text(
                'Catatan: ini referensi gerakan, bukan terjemahan otomatis kalimat penuh.',
                style: TextStyle(fontSize: 11, color: AppColors.muted, height: 1.4),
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
      padding: const EdgeInsets.all(20),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.muted, height: 1.4),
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
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MediaPlaceholder(caption: 'Referensi gerakan', height: 180),
              const SizedBox(height: 14),
              Text(
                word.word.toUpperCase(),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDeep,
                ),
              ),
              const SizedBox(height: 6),
              Text(word.meaning, style: const TextStyle(fontSize: 14, height: 1.4)),
              const SizedBox(height: 10),
              Text(
                'Kategori: ${word.category}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        if (related.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Kata terkait',
              style: TextStyle(fontSize: 12, color: AppColors.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final w in related)
                ActionChip(
                  label: Text(w.word.toUpperCase()),
                  backgroundColor: AppColors.primarySoft,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDeep,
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
