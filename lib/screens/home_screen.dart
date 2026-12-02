import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'favorites_screen.dart';
import 'text_to_sign_screen.dart';

/// Beranda: sapaan, pintu masuk kamera, riwayat terakhir, dan pintasan.
///
/// Tab Kamus, Riwayat, dan Akun sudah ada di navigasi bawah, jadi beranda tidak
/// lagi mengulang pintu masuk ke sana. Yang tersisa hanya aksi yang belum punya
/// tab: teks ke isyarat, favorit, dan halaman tentang.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSelectTab});

  /// Indeks tab: 1 = Kamus, 2 = Kamera, 3 = Riwayat, 4 = Akun.
  final ValueChanged<int> onSelectTab;

  void _push(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  void _openFavorites(BuildContext context) {
    if (authRepository.currentUser.isGuest) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Masuk sebagai member untuk memakai favorit.'),
          ),
        );
      onSelectTab(4);
      return;
    }
    _push(context, const FavoritesScreen());
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([authRepository, AppData.instance]),
        builder: (context, _) {
          final user = authRepository.currentUser;
          final recent = AppData.instance.history
              .take(3)
              .toList(growable: false);

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xxl,
            ),
            children: [
              _Header(user: user, onProfile: () => onSelectTab(4)),
              const SizedBox(height: AppSpacing.xl),
              _HeroCard(onTap: () => onSelectTab(2)),
              if (AppConfig.demoMode) ...[
                const SizedBox(height: AppSpacing.md),
                const InfoBanner(
                  tone: InfoTone.warning,
                  icon: Icons.science_outlined,
                  title: 'Mode pengembangan',
                  message:
                      'Pengenalan huruf masih memakai sampel lokal di perangkat, '
                      'bukan model BISINDO terlatih. Hasil ditandai sebagai demo.',
                ),
              ],
              if (recent.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxl),
                SectionHeader(
                  'Terakhir diterjemahkan',
                  actionLabel: 'Lihat semua',
                  onAction: () => onSelectTab(3),
                ),
                _RecentList(entries: recent, onTap: () => onSelectTab(3)),
              ],
              const SizedBox(height: AppSpacing.xxl),
              const SectionHeader('Pintasan'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Column(
                  children: [
                    _ShortcutTile(
                      icon: Icons.translate_rounded,
                      title: 'Teks ke Isyarat',
                      subtitle: 'Ketik kalimat lalu lihat isyaratnya',
                      onTap: () => _push(context, const TextToSignScreen()),
                    ),
                    const Divider(height: 1),
                    _ShortcutTile(
                      icon: Icons.favorite_border_rounded,
                      title: 'Kosakata favorit',
                      subtitle: user.isGuest
                          ? 'Masuk sebagai member untuk menyimpan'
                          : 'Kata yang kamu tandai',
                      background: AppColors.dangerSoft,
                      foreground: AppColors.danger,
                      onTap: () => _openFavorites(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              const _BisindoNote(),
            ],
          );
        },
      ),
    );
  }
}

String _greeting(DateTime now) {
  if (now.hour < 11) return 'Selamat pagi';
  if (now.hour < 15) return 'Selamat siang';
  if (now.hour < 19) return 'Selamat sore';
  return 'Selamat malam';
}

class _Header extends StatelessWidget {
  const _Header({required this.user, required this.onProfile});

  final AuthUser user;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final firstName = user.isGuest
        ? 'Tamu'
        : user.name.trim().split(RegExp(r'\s+')).first;

    return Row(
      children: [
        const LogoBadge(size: 44),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Gestura', style: AppText.title.copyWith(fontSize: 20)),
                  if (user.isGuest) ...[
                    const SizedBox(width: AppSpacing.sm),
                    const TagPill.neutral('TAMU'),
                  ],
                ],
              ),
              const SizedBox(height: 1),
              Text(
                '${_greeting(DateTime.now())}, $firstName',
                style: AppText.caption.copyWith(
                  fontSize: 12,
                  color: AppColors.muted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onProfile,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: user.isGuest
                    ? const Icon(
                        Icons.person_outline_rounded,
                        color: AppColors.ink,
                        size: 22,
                      )
                    : Text(
                        user.initials,
                        style: const TextStyle(
                          fontFamily: AppText.fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Kartu utama dengan gradien primer. Ini satu-satunya bidang berwarna pekat
/// di beranda, supaya perhatian langsung jatuh ke aksi menerjemahkan.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.primaryDeep],
              ),
            ),
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PENERJEMAH BISINDO',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Color(0xCCFFFFFF),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Mulai Menerjemahkan',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white,
                    fontSize: 24,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Arahkan kamera ke tangan untuk membaca ejaan jari Bisindo.',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Color(0xD9FFFFFF),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      onTap: onTap,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.photo_camera_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Buka Kamera',
                              style: TextStyle(
                                fontFamily: AppText.fontFamily,
                                color: AppColors.primary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Aksen dekoratif: lingkaran tipis, tanpa blur.
          Positioned(
            right: -36,
            top: -36,
            child: Container(
              width: 148,
              height: 148,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentList extends StatelessWidget {
  const _RecentList({required this.entries, required this.onTap});

  final List<HistoryEntry> entries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              onTap: onTap,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
              ),
              leading: RingThumb(
                size: 40,
                label: wordMonogram(entries[i].word),
              ),
              title: Text(
                entries[i].word,
                style: AppText.bodyStrong,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                formatDateTime(entries[i].time, separator: ' · '),
                style: AppText.caption,
              ),
              trailing: TagPill(
                '${entries[i].confidence}%',
                background: AppColors.primarySoft,
                foreground: AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.background = AppColors.primarySoft,
    this.foreground = AppColors.primary,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      leading: IconBadge(
        icon,
        size: 38,
        radius: 12,
        background: background,
        foreground: foreground,
      ),
      title: Text(title, style: AppText.bodyStrong),
      subtitle: Text(subtitle, style: AppText.caption),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.muted,
      ),
    );
  }
}

/// Catatan singkat; penjelasan lengkap ada di halaman Tentang.
class _BisindoNote extends StatelessWidget {
  const _BisindoNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 16,
          color: AppColors.muted,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'BISINDO tumbuh di komunitas Tuli. Gestura adalah alat bantu '
            'belajar, bukan pengganti penerjemah manusia.',
            style: AppText.caption.copyWith(height: 1.5),
          ),
        ),
      ],
    );
  }
}
