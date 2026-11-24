import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'text_to_sign_screen.dart';

class WordDetailScreen extends StatelessWidget {
  const WordDetailScreen({super.key, required this.word});
  final Word word;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Kosakata')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        children: [
          const MediaPlaceholder(
            caption: 'Gambar / video gerakan',
            height: 200,
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(word.word, style: AppText.display),
              ),
              const SizedBox(width: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: CategoryPill(word.category),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Block(
                  title: 'Arti',
                  child: Text(
                    word.meaning,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (word.example.isNotEmpty) ...[
                  const Divider(height: AppSpacing.xxl),
                  _Block(
                    title: 'Contoh penggunaan',
                    child: Text(
                      '“${word.example}”',
                      style: AppText.body.copyWith(
                        fontStyle: FontStyle.italic,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
                if (word.howTo.isNotEmpty) ...[
                  const Divider(height: AppSpacing.xxl),
                  _Block(
                    title: 'Cara melakukan gerakan',
                    child: Text(word.howTo, style: AppText.body),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.md,
          ),
          child: ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TextToSignScreen(initialQuery: word.word),
              ),
            ),
            icon: const Icon(Icons.translate_rounded, size: 18),
            label: const Text('Lihat di Teks ke Isyarat'),
          ),
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title.toUpperCase(), style: AppText.overline),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}
