import 'package:flutter/material.dart';

import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Form tambah / ubah kosakata. Jika [word] diisi, form dalam mode ubah.
class WordFormScreen extends StatefulWidget {
  const WordFormScreen({super.key, this.word});
  final Word? word;

  @override
  State<WordFormScreen> createState() => _WordFormScreenState();
}

class _WordFormScreenState extends State<WordFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _word;
  late final TextEditingController _meaning;
  late String _category;

  bool get _isEdit => widget.word != null;

  @override
  void initState() {
    super.initState();
    _word = TextEditingController(text: widget.word?.word ?? '');
    _meaning = TextEditingController(text: widget.word?.meaning ?? '');
    _category = widget.word?.category ?? AppData.categories.first;
  }

  @override
  void dispose() {
    _word.dispose();
    _meaning.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final data = AppData.instance;
    if (_isEdit) {
      data.updateWord(
        widget.word!.copyWith(
          word: _word.text.trim(),
          meaning: _meaning.text.trim(),
          category: _category,
        ),
      );
    } else {
      data.addWord(
        word: _word.text,
        meaning: _meaning.text,
        category: _category,
      );
    }

    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            _isEdit ? 'Kosakata diperbarui' : 'Kosakata ditambahkan',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Ubah Kosakata' : 'Tambah Kosakata'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.xxl,
          ),
          children: [
            const FieldLabel('Kata *'),
            TextFormField(
              controller: _word,
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Kata wajib diisi' : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Arti *'),
            TextFormField(
              controller: _meaning,
              minLines: 3,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Tuliskan arti kosakata',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Arti wajib diisi' : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Kategori'),
            DropdownButtonFormField<String>(
              initialValue: _category,
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
              items: [
                for (final c in AppData.categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Gambar / video gerakan'),
            DashedBox(
              onTap: () => ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(
                    content: Text('Unggah media belum tersedia di versi MVP.'),
                  ),
                ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconBadge(Icons.add_rounded, size: 38, radius: 12),
                  SizedBox(height: AppSpacing.sm),
                  Text('Pilih dari galeri', style: AppText.caption),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _save,
                    child: const Text('Simpan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
