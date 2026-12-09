import 'package:flutter/material.dart';

import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../core/community/community_info.dart';
import '../core/location/device_location_service.dart';
import '../core/preferences/app_preferences.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'community_detail_screen.dart';
import 'community_form_screen.dart';
import 'text_to_sign_screen.dart';
import 'two_way_chat_screen.dart';

/// Beranda minimalis Gestura: sapaan & lokasi GPS, 2 alat bantu unik, dan
/// info komunitas Tuli terdekat dengan gaya kartu selang-seling.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  CommunityCategory? _selectedCategory;

  void _push(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _detectPhoneLocation() async {
    final result = await AppPreferences.instance.detectLocationFromDevice();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final message = switch (result.status) {
      LocationDetectStatus.ok => result.cityLabel.isNotEmpty
          ? 'Lokasi: ${result.cityLabel} (${result.region})'
          : 'Wilayah: ${result.region}',
      LocationDetectStatus.permissionDenied =>
        'Izin lokasi ditolak. Pilih wilayah secara manual.',
      LocationDetectStatus.permissionPermanentlyDenied =>
        'Aktifkan izin lokasi di Pengaturan → Aplikasi → Gestura.',
      LocationDetectStatus.serviceDisabled =>
        'Nyalakan GPS HP lalu coba lagi.',
      LocationDetectStatus.unsupportedPlatform =>
        'Deteksi GPS otomatis tersedia di Android.',
      LocationDetectStatus.unavailable =>
        'Lokasi belum terbaca. Pilih wilayah secara manual.',
    };
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickRegion(BuildContext context) async {
    final current = AppPreferences.instance.selectedRegion;
    final p = AppPalette.of(context);

    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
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
              child: Text('Pilih Lokasi', style: AppText.heading),
            ),
            ListTile(
              leading: IconBadge(
                Icons.my_location_rounded,
                size: 36,
                background: p.primarySoft,
                foreground: p.primary,
              ),
              title: const Text('Deteksi otomatis dari HP'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(ctx, '__gps__'),
            ),
            const Divider(height: 1),
            for (final region in kCommunityRegions)
              ListTile(
                leading: Icon(
                  region == current &&
                          !AppPreferences.instance.isFromDeviceLocation
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: region == current
                      ? AppPalette.of(ctx).primary
                      : AppPalette.of(ctx).muted,
                ),
                title: Text(region),
                onTap: () => Navigator.pop(ctx, region),
              ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    if (chosen == '__gps__') {
      await _detectPhoneLocation();
      return;
    }
    await AppPreferences.instance.setSelectedRegion(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          authRepository,
          AppData.instance,
          AppPreferences.instance,
        ]),
        builder: (context, _) {
          final user = authRepository.currentUser;
          final prefs = AppPreferences.instance;
          final region = prefs.selectedRegion;
          final allPosts = AppData.instance.communityPostsFor(region);
          final posts = _selectedCategory == null
              ? allPosts
              : allPosts
                    .where((item) => item.category == _selectedCategory)
                    .toList(growable: false);

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.md,
              AppSpacing.screen,
              108,
            ),
            children: [
              _TopGreetingHeader(
                user: user,
                detecting: prefs.isDetectingLocation,
                onDetectLocation: _detectPhoneLocation,
              ),
              const SizedBox(height: AppSpacing.lg),
              _LocationHeroCard(
                locationLabel: prefs.locationDisplayLabel,
                region: region,
                isGps: prefs.isFromDeviceLocation,
                detecting: prefs.isDetectingLocation,
                postCount: allPosts.length,
                onTap: () => _pickRegion(context),
                onDetect: _detectPhoneLocation,
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: _QuickToolCard(
                      icon: Icons.swap_horiz_rounded,
                      title: 'Obrolan 2 Arah',
                      background: p.primarySoft,
                      foreground: p.primary,
                      onTap: () => _push(context, const TwoWayChatScreen()),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _QuickToolCard(
                      icon: Icons.translate_rounded,
                      title: 'Teks ke Isyarat',
                      background: p.surface,
                      foreground: p.ink,
                      onTap: () => _push(context, const TextToSignScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              SectionHeader(
                'Info Komunitas · $region',
                actionLabel: user.isAdmin ? '+ Tambah' : null,
                onAction: user.isAdmin
                    ? () => _push(context, const CommunityFormScreen())
                    : null,
              ),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _CategoryChip(
                      label: 'Semua',
                      selected: _selectedCategory == null,
                      onTap: () => setState(() => _selectedCategory = null),
                    ),
                    for (final category in CommunityCategory.values) ...[
                      const SizedBox(width: 8),
                      _CategoryChip(
                        label: category.label,
                        selected: _selectedCategory == category,
                        onTap: () =>
                            setState(() => _selectedCategory = category),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (posts.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Center(
                    child: Text(
                      'Belum ada info untuk kategori ini.',
                      style: AppText.caption.copyWith(color: p.muted),
                    ),
                  ),
                )
              else
                for (var i = 0; i < posts.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.md),
                  _AlternatingCommunityCard(
                    post: posts[i],
                    darkVariant: i.isEven,
                    onTap: () => _push(
                      context,
                      CommunityDetailScreen(post: posts[i]),
                    ),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}

String _greeting(DateTime now) {
  if (now.hour < 11) return 'Selamat pagi,';
  if (now.hour < 15) return 'Selamat siang,';
  if (now.hour < 19) return 'Selamat sore,';
  return 'Selamat malam,';
}

class _TopGreetingHeader extends StatelessWidget {
  const _TopGreetingHeader({
    required this.user,
    required this.detecting,
    required this.onDetectLocation,
  });

  final AuthUser user;
  final bool detecting;
  final VoidCallback onDetectLocation;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final displayName = user.isGuest ? 'Sahabat Gestura' : user.name;

    return Row(
      children: [
        user.isGuest
            ? const LogoBadge(size: 42)
            : Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.navyCard,
                ),
                alignment: Alignment.center,
                child: Text(
                  user.initials,
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(DateTime.now()),
                style: AppText.caption.copyWith(color: p.muted, fontSize: 12.5),
              ),
              Text(
                displayName,
                style: AppText.title.copyWith(fontSize: 20, color: p.ink),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        detecting
            ? Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.surface,
                  border: Border.all(color: p.border),
                ),
                alignment: Alignment.center,
                child: const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : CircleIconButton(
                icon: Icons.my_location_rounded,
                tooltip: 'Deteksi lokasi HP',
                onTap: onDetectLocation,
              ),
      ],
    );
  }
}

class _LocationHeroCard extends StatelessWidget {
  const _LocationHeroCard({
    required this.locationLabel,
    required this.region,
    required this.isGps,
    required this.detecting,
    required this.postCount,
    required this.onTap,
    required this.onDetect,
  });

  final String locationLabel;
  final String region;
  final bool isGps;
  final bool detecting;
  final int postCount;
  final VoidCallback onTap;
  final VoidCallback onDetect;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.navyCard,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isGps ? 'Lokasi GPS HP' : 'Wilayah Komunitas',
                      style: const TextStyle(
                        fontFamily: AppText.fontFamily,
                        color: Color(0xB8FFFFFF),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      locationLabel,
                      style: const TextStyle(
                        fontFamily: AppText.fontFamily,
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$postCount info terdekat · Ketuk untuk ubah',
                      style: const TextStyle(
                        fontFamily: AppText.fontFamily,
                        color: Color(0x9EFFFFFF),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              InkWell(
                onTap: detecting ? null : onDetect,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.my_location_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        detecting ? '...' : 'GPS',
                        style: const TextStyle(
                          fontFamily: AppText.fontFamily,
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickToolCard extends StatelessWidget {
  const _QuickToolCard({
    required this.icon,
    required this.title,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      onTap: onTap,
      child: Row(
        children: [
          IconBadge(
            icon,
            size: 38,
            radius: 12,
            background: background,
            foreground: foreground,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: AppText.bodyStrong.copyWith(fontSize: 13.5),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: selected ? p.navyCard : p.surface,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected ? p.navyCard : p.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppText.fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : p.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Card berita minimalis yang seluruhnya aktif dan bergaya selang-seling.
class _AlternatingCommunityCard extends StatelessWidget {
  const _AlternatingCommunityCard({
    required this.post,
    required this.darkVariant,
    required this.onTap,
  });

  final CommunityPost post;
  final bool darkVariant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final bgColor = darkVariant ? p.navyCard : p.surface;
    final titleColor = darkVariant ? Colors.white : p.ink;
    final bodyColor = darkVariant ? const Color(0xCCFFFFFF) : p.muted;
    final pillBg =
        darkVariant ? Colors.white.withValues(alpha: 0.16) : p.primarySoft;
    final pillFg = darkVariant ? Colors.white : p.primary;
    final arrowBg = darkVariant ? Colors.white : p.navyCard;
    final arrowFg = darkVariant ? AppColors.primary : Colors.white;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: darkVariant ? null : Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TagPill(
                          post.category.label,
                          background: pillBg,
                          foreground: pillFg,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          post.region,
                          style: AppText.caption.copyWith(color: bodyColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      post.title,
                      style: AppText.heading.copyWith(
                        color: titleColor,
                        fontSize: 15.5,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: arrowBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 17,
                  color: arrowFg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
