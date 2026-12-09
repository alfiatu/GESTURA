import 'package:flutter/material.dart';

import '../core/auth/auth_service.dart';
import '../core/media/device_photo_picker.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Form tambah / ubah kosakata beserta foto gerakan isyarat (khusus Admin).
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
  late final TextEditingController _example;
  late final TextEditingController _howTo;
  late final TextEditingController _imageUrl;
  late String _category;
  bool _saving = false;
  bool _pickingPhoto = false;

  bool get _isEdit => widget.word != null;

  @override
  void initState() {
    super.initState();
    _word = TextEditingController(text: widget.word?.word ?? '');
    _meaning = TextEditingController(text: widget.word?.meaning ?? '');
    _example = TextEditingController(text: widget.word?.example ?? '');
    _howTo = TextEditingController(text: widget.word?.howTo ?? '');
    _imageUrl = TextEditingController(text: widget.word?.imageUrl ?? '');
    final initialCategory = widget.word?.category;
    _category = (initialCategory != null &&
            AppData.categories.contains(initialCategory))
        ? initialCategory
        : AppData.categories.first;
  }

  @override
  void dispose() {
    _word.dispose();
    _meaning.dispose();
    _example.dispose();
    _howTo.dispose();
    _imageUrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    try {
      final encoded = await DevicePhotoPicker.pickCompressedPhoto();
      if (!mounted) return;
      if (encoded != null) {
        if (encoded.length > 900000) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'Ukuran foto terlalu besar (> 900 KB) untuk server. Pilih foto yang lebih ringan atau gunakan URL.',
                ),
              ),
            );
          return;
        }
        setState(() => _imageUrl.text = encoded);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Gagal memilih foto dari galeri: $error')),
        );
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;

    final data = AppData.instance;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);

    try {
      if (_isEdit) {
        await data.updateWord(
          widget.word!.copyWith(
            word: _word.text.trim(),
            meaning: _meaning.text.trim(),
            category: _category,
            example: _example.text.trim(),
            howTo: _howTo.text.trim(),
            imageUrl: _imageUrl.text.trim(),
          ),
        );
      } else {
        await data.addWord(
          word: _word.text,
          meaning: _meaning.text,
          category: _category,
          example: _example.text,
          howTo: _howTo.text,
          imageUrl: _imageUrl.text,
        );
      }

      if (!mounted) return;
      navigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _isEdit ? 'Kosakata diperbarui' : 'Kosakata ditambahkan',
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      final reason = error is AppDataException
          ? error.message
          : 'Gagal menyimpan kosakata ($error). Pastikan koneksi dan izin Admin aktif.';
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(reason)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    if (!authRepository.currentUser.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kosakata')),
        body: const Center(
          child: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Akses ditolak',
            message: 'Hanya admin yang boleh menambah atau mengubah kamus.',
          ),
        ),
      );
    }

    final previewUrl = _imageUrl.text.trim();
    final isDataUri = previewUrl.startsWith('data:image/');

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
            const FieldLabel('Foto Gerakan (Admin)'),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (previewUrl.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        height: 170,
                        width: double.infinity,
                        child: SignImageView(
                          imageUrl: previewUrl,
                          fit: BoxFit.contain,
                        ),
                      ),
                    )
                  else
                    Container(
                      height: 110,
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 28,
                            color: p.primary,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Belum ada foto isyarat',
                            style: AppText.caption.copyWith(color: p.muted),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      if (DevicePhotoPicker.isSupported)
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _pickingPhoto ? null : _pickPhoto,
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 18,
                            ),
                            label: Text(
                              _pickingPhoto ? 'Memuat...' : 'Pilih dari Galeri',
                            ),
                          ),
                        ),
                      if (DevicePhotoPicker.isSupported &&
                          previewUrl.isNotEmpty)
                        const SizedBox(width: 8),
                      if (previewUrl.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => setState(() => _imageUrl.clear()),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Hapus'),
                        ),
                    ],
                  ),
                  if (!isDataUri) ...[
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _imageUrl,
                      keyboardType: TextInputType.url,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Atau tempel URL foto (https://...)',
                        prefixIcon: Icon(Icons.link_rounded, color: p.muted),
                      ),
                      validator: (v) {
                        final clean = v?.trim() ?? '';
                        if (clean.isEmpty) return null;
                        final valid = clean.startsWith('https://') ||
                            clean.startsWith('http://') ||
                            clean.startsWith('assets/') ||
                            clean.startsWith('data:image/');
                        return valid
                            ? null
                            : 'Gunakan foto galeri, URL https://, atau assets/...';
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Kata *'),
            TextFormField(
              controller: _word,
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Kata wajib diisi' : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Terjemahan / Arti *'),
            TextFormField(
              controller: _meaning,
              minLines: 2,
              maxLines: 4,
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
            const FieldLabel('Contoh kalimat'),
            TextFormField(
              controller: _example,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Opsional',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Panduan gerakan'),
            TextFormField(
              controller: _howTo,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Opsional',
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
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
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
