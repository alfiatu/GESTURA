import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/auth/auth_service.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'word_detail_screen.dart';
import 'word_form_screen.dart';

/// Kamus Bisindo minimalis: header Navy melengkung + kartu foto & terjemahan.
/// Penambahan/perubahan kosakata dan foto hanya dapat diakses oleh Admin.
class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  static const _all = 'Semua';
  static const _fav = 'Favorit';

  final _search = TextEditingController();
  String _query = '';
  String _category = _all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openFilterSheet(
    BuildContext context,
    List<String> filters,
    String activeCategory,
  ) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.xs,
                  AppSpacing.screen,
                  AppSpacing.sm,
                ),
                child: Text('Kategori', style: AppText.heading),
              ),
              for (final f in filters)
                ListTile(
                  leading: Icon(
                    f == activeCategory
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: f == activeCategory
                        ? AppPalette.of(ctx).primary
                        : AppPalette.of(ctx).muted,
                  ),
                  title: Text(f),
                  onTap: () => Navigator.pop(ctx, f),
                ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
    if (chosen != null) {
      setState(() => _category = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([AppData.instance, authRepository]),
      builder: (context, _) {
        final user = authRepository.currentUser;
        final isGuest = user.isGuest;
        final filters = [
          _all,
          if (!isGuest) _fav,
          ...AppData.categories,
        ];
        final activeCategory =
            (isGuest && _category == _fav) ? _all : _category;
        final isFavFilter = activeCategory == _fav;
        final searched = AppData.instance.searchWords(
          _query,
          category: isFavFilter ? null : activeCategory,
        );
        final items = isFavFilter
            ? searched
                  .where((w) => AppData.instance.isFavorite(w.id))
                  .toList()
            : searched;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            body: Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: p.navyCard,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(28),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        AppSpacing.md,
                        AppSpacing.screen,
                        AppSpacing.lg,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Kamus Bisindo',
                                      style: TextStyle(
                                        fontFamily: AppText.fontFamily,
                                        fontSize: 24,
                                        height: 1.2,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.4,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Foto & terjemahan isyarat',
                                      style: TextStyle(
                                        fontFamily: AppText.fontFamily,
                                        fontSize: 13.5,
                                        color: Color(0xB8FFFFFF),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (user.isAdmin)
                                CircleIconButton(
                                  icon: Icons.add_rounded,
                                  tooltip: 'Tambah kosakata & foto',
                                  background:
                                      Colors.white.withValues(alpha: 0.14),
                                  foreground: Colors.white,
                                  borderColor: Colors.transparent,
                                  size: 40,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const WordFormScreen(),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _search,
                                  onChanged: (v) =>
                                      setState(() => _query = v),
                                  textInputAction: TextInputAction.search,
                                  style: TextStyle(
                                    fontFamily: AppText.fontFamily,
                                    fontSize: 14,
                                    color: p.ink,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Cari kata atau arti...',
                                    filled: true,
                                    fillColor: p.surface,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 11,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadii.pill),
                                      borderSide: BorderSide.none,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadii.pill),
                                      borderSide: BorderSide.none,
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadii.pill),
                                      borderSide: BorderSide.none,
                                    ),
                                    prefixIcon: Icon(
                                      Icons.search_rounded,
                                      color: p.muted,
                                    ),
                                    suffixIcon: _query.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: 'Hapus',
                                            onPressed: () {
                                              _search.clear();
                                              setState(() => _query = '');
                                            },
                                            icon: Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: p.muted,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              CircleIconButton(
                                icon: Icons.tune_rounded,
                                tooltip: 'Filter kategori',
                                background: p.surface,
                                foreground: p.ink,
                                borderColor: Colors.transparent,
                                size: 46,
                                onTap: () => _openFilterSheet(
                                  context,
                                  filters,
                                  activeCategory,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),
                if (activeCategory != _all) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screen,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InputChip(
                        label: Text('Kategori: $activeCategory'),
                        onDeleted: () => setState(() => _category = _all),
                        backgroundColor: p.primarySoft,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],

                Expanded(
                  child: AppData.instance.isLoadingWords &&
                          AppData.instance.words.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : items.isEmpty
                      ? EmptyState(
                          icon: isFavFilter
                              ? Icons.favorite_border_rounded
                              : AppData.instance.words.isEmpty
                              ? Icons.cloud_off_rounded
                              : Icons.search_off_rounded,
                          title: isFavFilter
                              ? 'Belum ada favorit'
                              : AppData.instance.words.isEmpty
                              ? 'Kamus masih kosong'
                              : 'Tidak ditemukan',
                          message: isFavFilter
                              ? 'Tandai kosakata dari detail kamus.'
                              : 'Coba kata kunci atau kategori lain.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screen,
                            AppSpacing.xs,
                            AppSpacing.screen,
                            108,
                          ),
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, i) {
                            final w = items[i];
                            return _DictionaryCard(
                              word: w,
                              isFavorite: AppData.instance.isFavorite(w.id),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => WordDetailScreen(word: w),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DictionaryCard extends StatelessWidget {
  const _DictionaryCard({
    required this.word,
    required this.isFavorite,
    required this.onTap,
  });

  final Word word;
  final bool isFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          // Slot foto & inisial yang konsisten
          _PhotoSlot(word: word),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        word.word,
                        style: AppText.bodyStrong.copyWith(fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '· ${word.category}',
                      style: AppText.caption.copyWith(
                        color: p.muted,
                        fontSize: 11.5,
                      ),
                    ),
                    if (isFavorite) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.favorite_rounded,
                        size: 13,
                        color: AppColors.danger,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  word.meaning,
                  style: AppText.caption.copyWith(color: p.muted, fontSize: 12.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.primarySoft,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: p.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({required this.word});
  final Word word;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    if (word.hasImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 56,
          height: 56,
          child: SignImageView(
            imageUrl: word.imageUrl,
            fit: BoxFit.cover,
            fallbackLabel: wordMonogram(word.word),
          ),
        ),
      );
    }
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            wordMonogram(word.word),
            style: TextStyle(
              fontFamily: AppText.fontFamily,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: p.primary,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 3),
          Icon(
            Icons.image_outlined,
            size: 12,
            color: p.muted,
          ),
        ],
      ),
    );
  }
}
