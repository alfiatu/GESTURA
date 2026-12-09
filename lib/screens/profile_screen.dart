import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/auth/auth_repository.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/auth_user.dart';
import '../core/community/community_info.dart';
import '../core/location/device_location_service.dart';
import '../core/preferences/app_preferences.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'about_screen.dart';
import 'admin_screen.dart';
import 'favorites_screen.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// Profil pengguna aktif (tamu, member, atau admin) beserta preferensi
/// tampilan (tema, ukuran huruf, wilayah komunitas).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _openFavorites(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FavoritesScreen()),
    );
  }

  Future<void> _editName(BuildContext context, AuthUser user) async {
    final controller = TextEditingController(text: user.name);
    final formKey = GlobalKey<FormState>();
    final updatedName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah nama profil'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nama lengkap',
              hintText: 'Minimal 3 karakter',
            ),
            validator: (v) {
              final clean = v?.trim() ?? '';
              if (clean.isEmpty) return 'Nama wajib diisi';
              if (clean.length < 3) return 'Nama minimal 3 karakter';
              return null;
            },
            onFieldSubmitted: (_) {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updatedName == null || updatedName == user.name || !context.mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    try {
      await authRepository.updateProfileName(updatedName);
      if (!context.mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Nama profil diperbarui.')));
    } on AuthException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _sendPasswordReset(BuildContext context, AuthUser user) async {
    if (user.email.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atur ulang kata sandi?'),
        content: Text(
          AppData.instance.isRemote
              ? 'Tautan atur ulang kata sandi akan dikirim ke ${user.email}.'
              : 'Kirim permintaan atur ulang kata sandi untuk ${user.email}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await authRepository.sendPasswordReset(user.email);
      if (!context.mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              AppData.instance.isRemote
                  ? 'Tautan atur ulang sandi dikirim ke ${user.email}.'
                  : 'Permintaan reset sandi dicatat (mode pratinjau lokal).',
            ),
          ),
        );
    } on AuthException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _pickThemeMode(BuildContext context) async {
    final current = AppPreferences.instance.themeMode;
    final chosen = await showModalBottomSheet<ThemeMode>(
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
              child: Text('Pilih tema tampilan', style: AppText.heading),
            ),
            for (final option in const [
              (ThemeMode.system, 'Ikuti sistem', Icons.brightness_auto_rounded),
              (ThemeMode.light, 'Terang', Icons.light_mode_outlined),
              (ThemeMode.dark, 'Gelap', Icons.dark_mode_outlined),
            ])
              ListTile(
                leading: Icon(option.$3),
                title: Text(option.$2),
                trailing: option.$1 == current
                    ? Icon(
                        Icons.check_rounded,
                        color: AppPalette.of(ctx).primary,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, option.$1),
              ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
    if (chosen != null) {
      await AppPreferences.instance.setThemeMode(chosen);
    }
  }

  Future<void> _pickTextScale(BuildContext context) async {
    final current = AppPreferences.instance.textScale;
    final chosen = await showModalBottomSheet<TextScalePreset>(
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
              child: Text('Ukuran huruf', style: AppText.heading),
            ),
            for (final preset in TextScalePreset.values)
              ListTile(
                title: Text(
                  preset.label,
                  style: TextStyle(fontSize: 15 * preset.factor),
                ),
                subtitle: Text('${(preset.factor * 100).round()}%'),
                trailing: preset == current
                    ? Icon(
                        Icons.check_rounded,
                        color: AppPalette.of(ctx).primary,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, preset),
              ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
    if (chosen != null) {
      await AppPreferences.instance.setTextScale(chosen);
    }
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
              child: Text('Lokasi komunitas terdekat', style: AppText.heading),
            ),
            ListTile(
              leading: IconBadge(
                Icons.my_location_rounded,
                size: 36,
                background: p.primarySoft,
                foreground: p.primary,
              ),
              title: const Text('Deteksi otomatis dari HP'),
              subtitle: const Text('Gunakan GPS/jaringan perangkat'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(ctx, '__gps__'),
            ),
            const Divider(height: 1),
            for (final region in kCommunityRegions)
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(region),
                trailing: region == current &&
                        !AppPreferences.instance.isFromDeviceLocation
                    ? Icon(
                        Icons.check_rounded,
                        color: AppPalette.of(ctx).primary,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, region),
              ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    if (chosen == '__gps__') {
      final result = await AppPreferences.instance.detectLocationFromDevice();
      if (!context.mounted) return;
      final text = result.status == LocationDetectStatus.ok
          ? 'Lokasi HP terdeteksi: ${AppPreferences.instance.locationDisplayLabel}.'
          : 'Lokasi HP belum tersedia. Pilih wilayah secara manual.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
      return;
    }
    await AppPreferences.instance.setSelectedRegion(chosen);
  }

  Future<void> _signOut(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await authRepository.signOut();
    if (!context.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Kamu sekarang sebagai tamu.')));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([authRepository, AppPreferences.instance]),
      builder: (context, _) {
        final user = authRepository.currentUser;
        final prefs = AppPreferences.instance;

        return Scaffold(
          appBar: AppBar(title: const Text('Akun & Preferensi')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              108,
            ),
            children: [
              _IdentityCard(
                user: user,
                onEditName: user.isGuest ? null : () => _editName(context, user),
              ),
              const SizedBox(height: AppSpacing.xl),
              if (user.isGuest)
                const _GuestActions()
              else ...[
                const SectionHeader('Akun'),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        leading: const IconBadge(
                          Icons.edit_outlined,
                          size: 38,
                          radius: 12,
                        ),
                        title: const Text('Ubah nama profil'),
                        subtitle: Text(user.name),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _editName(context, user),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        leading: IconBadge(
                          Icons.lock_reset_rounded,
                          size: 38,
                          radius: 12,
                          background: p.accentSoft,
                          foreground: p.accentInk,
                        ),
                        title: const Text('Atur ulang kata sandi'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _sendPasswordReset(context, user),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        leading: IconBadge(
                          Icons.favorite_border_rounded,
                          size: 38,
                          radius: 12,
                          background: p.dangerSoft,
                          foreground: p.dangerInk,
                        ),
                        title: const Text('Kosakata favorit'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openFavorites(context),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        leading: IconBadge(
                          Icons.logout_rounded,
                          size: 38,
                          radius: 12,
                          background: p.bg,
                          foreground: p.muted,
                        ),
                        title: const Text('Keluar'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _signOut(context),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader('Preferensi'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      leading: const IconBadge(
                        Icons.dark_mode_outlined,
                        size: 38,
                        radius: 12,
                      ),
                      title: const Text('Tema tampilan'),
                      subtitle: Text(prefs.themeModeLabel),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _pickThemeMode(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      leading: const IconBadge(
                        Icons.format_size_rounded,
                        size: 38,
                        radius: 12,
                      ),
                      title: const Text('Ukuran huruf'),
                      subtitle: Text(prefs.textScale.label),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _pickTextScale(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      leading: IconBadge(
                        Icons.location_on_outlined,
                        size: 38,
                        radius: 12,
                        background: p.successSoft,
                        foreground: p.successInk,
                      ),
                      title: const Text('Wilayah komunitas Tuli'),
                      subtitle: Text(
                        prefs.isFromDeviceLocation
                            ? '${prefs.locationDisplayLabel} (dari HP)'
                            : prefs.selectedRegion,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _pickRegion(context),
                    ),
                  ],
                ),
              ),
              if (user.isAdmin) ...[
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader('Panel Admin'),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    leading: const IconBadge(
                      Icons.admin_panel_settings_rounded,
                      size: 38,
                      radius: 12,
                    ),
                    title: const Text('Buka Panel Admin'),
                    subtitle: const Text(
                      'Kelola kosakata, pengguna, dan status sistem',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AdminScreen()),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader('Lainnya'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  leading: IconBadge(
                    Icons.info_outline_rounded,
                    size: 38,
                    radius: 12,
                    background: p.bg,
                    foreground: p.muted,
                  ),
                  title: const Text('Tentang aplikasi'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Center(
                child: Text(
                  '${AppConfig.appName} ${AppConfig.version} '
                  '(${AppConfig.buildLabel})',
                  style: AppText.caption.copyWith(color: p.muted),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user, this.onEditName});

  final AuthUser user;
  final VoidCallback? onEditName;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: p.navyCard,
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.16),
            ),
            alignment: Alignment.center,
            child: user.isGuest
                ? const Icon(
                    Icons.person_outline_rounded,
                    size: 30,
                    color: Colors.white,
                  )
                : Text(
                    user.initials,
                    style: const TextStyle(
                      fontFamily: AppText.fontFamily,
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (user.email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    style: const TextStyle(
                      fontFamily: AppText.fontFamily,
                      fontSize: 12,
                      color: Color(0xCCFFFFFF),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (user.isGuest) ...[
                  const SizedBox(height: 2),
                  const Text(
                    'Masuk untuk menyinkronkan riwayat & favorit',
                    style: TextStyle(
                      fontFamily: AppText.fontFamily,
                      fontSize: 12,
                      color: Color(0xCCFFFFFF),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                if (!user.isGuest)
                  TagPill(
                    user.role.label,
                    background: Colors.white.withValues(alpha: 0.18),
                    foreground: Colors.white,
                  ),
              ],
            ),
          ),
          if (onEditName != null)
            IconButton(
              tooltip: 'Ubah nama profil',
              onPressed: onEditName,
              icon: const Icon(Icons.edit_outlined, color: Colors.white),
            ),
        ],
      ),
    );
  }
}

class _GuestActions extends StatelessWidget {
  const _GuestActions();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          ),
          child: const Text('Masuk'),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const RegisterScreen()),
          ),
          child: const Text('Buat akun'),
        ),
      ],
    );
  }
}
