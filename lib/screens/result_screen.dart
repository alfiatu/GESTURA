import 'package:flutter/material.dart';

import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.result});
  final RecognitionResult result;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _saved = false;

  void _save() {
    AppData.instance.addHistory(widget.result);
    setState(() => _saved = true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Disimpan ke riwayat')));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;

    return Scaffold(
      appBar: AppBar(title: const Text('Hasil Terjemahan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        children: [
          const MediaPlaceholder(
            caption: 'Gambar input',
            height: 190,
            showPlay: false,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('HASIL PENGENALAN', style: AppText.overline),
                    ),
                    Text(formatDateTime(r.time), style: AppText.caption),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(r.word, style: AppText.display),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Tingkat keyakinan', style: AppText.label),
                    ),
                    Text(
                      '${r.confidence}%',
                      style: AppText.bodyStrong,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: r.confidence / 100,
                    minHeight: 8,
                    color: AppColors.primary,
                    backgroundColor: AppColors.primarySoft,
                  ),
                ),
                if (r.alternatives.isNotEmpty) ...[
                  const Divider(height: AppSpacing.xxl),
                  const Text('KEMUNGKINAN LAIN', style: AppText.overline),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final alt in r.alternatives)
                        Text(
                          '${alt.key} ${alt.value}%',
                          style: AppText.bodyStrong.copyWith(fontSize: 14),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          ElevatedButton.icon(
            onPressed: _saved ? null : _save,
            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
            label: Text(_saved ? 'Tersimpan' : 'Simpan ke Riwayat'),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Terjemahkan Lagi'),
          ),
        ],
      ),
    );
  }
}
