import 'package:flutter/material.dart';

import '../core/auth/auth_service.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'fullscreen_display_screen.dart';
import 'login_screen.dart';
import 'text_to_sign_screen.dart';
import 'word_form_screen.dart';

/// Detail satu entri kamus: menampilkan foto gerakan (dikelola Admin) dan
/// terjemahan secara minimalis dan rapi.
class WordDetailScreen extends StatelessWidget {
  const WordDetailScreen({super.key, required this.word});
  final Word word;

  Word _resolveLatest() {
    for (final w in AppData.instance.words) {
      if (w.id == word.id) return w;
    }
    return word;
  }

  bool _isSingleLetter(Word w) =>
      w.word.trim().length == 1 &&
      RegExp(r'^[A-Za-z]$').hasMatch(w.word.trim());

  Future<void> _toggleFavorite(BuildContext context, Word current) async {
    final messenger = ScaffoldMessenger.of(context);
    if (authRepository.currentUser.isGuest) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Masuk untuk menyimpan favorit.'),
            action: SnackBarAction(
              label: 'Masuk',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              ),
            ),
          ),
        );
      return;
    }

    final wasFavorite = AppData.instance.isFavorite(current.id);
    try {
      await AppData.instance.toggleFavorite(current.id);
      if (!context.mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              wasFavorite ? 'Dihapus dari favorit.' : 'Disimpan ke favorit.',
            ),
          ),
        );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              error is AppDataException
                  ? error.message
                  : 'Gagal mengubah favorit.',
            ),
          ),
        );
    }
  }

  void _openFullscreen(BuildContext context, Word current) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenDisplayScreen(
          text: current.word,
          subtitle: current.meaning,
        ),
      ),
    );
  }

  void _zoomImage(BuildContext context, Word current) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(current.word),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            SizedBox(
              height: 360,
              width: double.infinity,
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 3.5,
                child: SignImageView(
                  imageUrl: current.imageUrl,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([AppData.instance, authRepository]),
      builder: (context, _) {
        final current = _resolveLatest();
        final isAdmin = authRepository.currentUser.isAdmin;
        final favorite = AppData.instance.isFavorite(current.id);
        final isSingle = _isSingleLetter(current);

        return Scaffold(
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    // Hero Foto & Tombol Navigasi
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(28),
                        ),
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screen,
                            AppSpacing.sm,
                            AppSpacing.screen,
                            AppSpacing.xl,
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  CircleIconButton(
                                    icon: Icons.arrow_back_ios_new_rounded,
                                    tooltip: 'Kembali',
                                    onTap: () => Navigator.maybePop(context),
                                  ),
                                  Row(
                                    children: [
                                      if (isAdmin) ...[
                                        CircleIconButton(
                                          icon: Icons.edit_outlined,
                                          tooltip: 'Kelola kosakata & foto',
                                          onTap: () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => WordFormScreen(
                                                word: current,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      CircleIconButton(
                                        icon: Icons.open_in_full_rounded,
                                        tooltip: 'Tampilkan layar penuh',
                                        onTap: () =>
                                            _openFullscreen(context, current),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              if (current.hasImage)
                                GestureDetector(
                                  onTap: () => _zoomImage(context, current),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: SizedBox(
                                      height: 210,
                                      width: double.infinity,
                                      child: SignImageView(
                                        imageUrl: current.imageUrl,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  height: 170,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: p.surface.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.photo_camera_back_outlined,
                                        size: 34,
                                        color: p.muted,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Foto belum ditambahkan',
                                        style: AppText.caption.copyWith(
                                          color: p.muted,
                                        ),
                                      ),
                                      if (isAdmin) ...[
                                        const SizedBox(height: 8),
                                        FilledButton.tonalIcon(
                                          onPressed: () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => WordFormScreen(
                                                word: current,
                                              ),
                                            ),
                                          ),
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 36),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.add_a_photo_outlined,
                                            size: 16,
                                          ),
                                          label: const Text('Tambah Foto'),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Konten terjemahan minimalis
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        AppSpacing.lg,
                        AppSpacing.screen,
                        AppSpacing.xxl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      current.word,
                                      style: AppText.display.copyWith(
                                        color: p.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      current.category,
                                      style: AppText.caption.copyWith(
                                        color: p.muted,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Material(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () =>
                                      _toggleFavorite(context, current),
                                  child: Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: p.border),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      favorite
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      color: favorite
                                          ? AppColors.danger
                                          : p.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: AppSpacing.xl),
                          const SectionHeader('Terjemahan'),
                          Text(
                            current.meaning,
                            style: AppText.body.copyWith(color: p.ink),
                          ),
                          if (current.example.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.lg),
                            const SectionHeader('Contoh'),
                            Text(
                              '“${current.example}”',
                              style: AppText.body.copyWith(
                                fontStyle: FontStyle.italic,
                                color: p.muted,
                              ),
                            ),
                          ],
                          if (current.howTo.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.lg),
                            const SectionHeader('Gerakan'),
                            Text(
                              current.howTo,
                              style: AppText.body.copyWith(color: p.ink),
                            ),
                          ],
                          if (isSingle && isAdmin) ...[
                            const SizedBox(height: AppSpacing.lg),
                            TextButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CameraScreen(
                                    initialLetter: current.word
                                        .trim()
                                        .toUpperCase(),
                                    startInTrainingMode: true,
                                  ),
                                ),
                              ),
                              icon: const Icon(
                                Icons.photo_camera_outlined,
                                size: 18,
                              ),
                              label: Text('Latih ${current.word} (Admin)'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.sm,
                    AppSpacing.screen,
                    AppSpacing.md,
                  ),
                  child: PrimaryActionPill(
                    label: 'Teks ke Isyarat',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TextToSignScreen(
                          initialQuery: current.word,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
