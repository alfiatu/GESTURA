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
        padding: const EdgeInsets.all(16),
        children: [
          const MediaPlaceholder(caption: 'Gambar / video gerakan', height: 200),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  word.word.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.tealDark,
                  ),
                ),
              ),
              CategoryPill(word.category),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: AppColors.border),
          ),
          _Section(
            title: 'Arti',
            child: Text(
              word.meaning,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ),
          if (word.example.isNotEmpty)
            _Section(
              title: 'Contoh penggunaan',
              child: Text(
                '"${word.example}"',
                style: const TextStyle(
                  fontSize: 15,
                  fontStyle: FontStyle.italic,
                  height: 1.4,
                ),
              ),
            ),
          if (word.howTo.isNotEmpty)
            _Section(
              title: 'Cara melakukan gerakan',
              child: Text(
                word.howTo,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: ElevatedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TextToSignScreen(initialQuery: word.word),
              ),
            ),
            child: const Text('Lihat di Teks ke Isyarat'),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}
