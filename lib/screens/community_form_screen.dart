import 'package:flutter/material.dart';

import '../core/auth/auth_service.dart';
import '../core/community/community_info.dart';
import '../core/preferences/app_preferences.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Form tambah berita / info komunitas Tuli. Khusus Admin.
class CommunityFormScreen extends StatefulWidget {
  const CommunityFormScreen({super.key});

  @override
  State<CommunityFormScreen> createState() => _CommunityFormScreenState();
}

class _CommunityFormScreenState extends State<CommunityFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _location = TextEditingController();
  final _summary = TextEditingController();
  final _body = TextEditingController();
  final _contact = TextEditingController();

  CommunityCategory _category = CommunityCategory.kegiatan;
  late String _region;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final preferred = AppPreferences.instance.selectedRegion;
    _region = kCommunityRegions.contains(preferred)
        ? preferred
        : kCommunityRegions.first;
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _summary.dispose();
    _body.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await AppData.instance.addCommunityPost(
        title: _title.text,
        category: _category,
        region: _region,
        location: _location.text,
        summary: _summary.text,
        body: _body.text,
        contactHint: _contact.text,
      );
      if (!mounted) return;
      navigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Info komunitas ditambahkan.')),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              error is AppDataException
                  ? error.message
                  : 'Gagal menyimpan info komunitas.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!authRepository.currentUser.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tambah Info Komunitas')),
        body: const Center(
          child: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Akses ditolak',
            message: 'Hanya admin yang boleh menambahkan info komunitas.',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Info Komunitas')),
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
            const FieldLabel('Judul *'),
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Contoh: Kelas BISINDO Terbuka Malang',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Judul wajib diisi' : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('Kategori'),
                      DropdownButtonFormField<CommunityCategory>(
                        initialValue: _category,
                        items: [
                          for (final c in CommunityCategory.values)
                            DropdownMenuItem(value: c, child: Text(c.label)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _category = v);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('Wilayah'),
                      DropdownButtonFormField<String>(
                        initialValue: _region,
                        items: [
                          for (final r in kCommunityRegions)
                            DropdownMenuItem(value: r, child: Text(r)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _region = v);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Lokasi / tempat'),
            TextFormField(
              controller: _location,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Contoh: Kota Malang, Jawa Timur',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Ringkasan singkat *'),
            TextFormField(
              controller: _summary,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Ringkasan 1–2 kalimat yang tampil di Beranda',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Ringkasan wajib diisi'
                  : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Isi lengkap *'),
            TextFormField(
              controller: _body,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Tulis detail kegiatan, berita, atau info komunitas...',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Isi wajib diisi' : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Catatan / kontak (opsional)'),
            TextFormField(
              controller: _contact,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Contoh: Info pendaftaran di akun resmi komunitas',
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Menyimpan...' : 'Publikasikan'),
            ),
          ],
        ),
      ),
    );
  }
}
