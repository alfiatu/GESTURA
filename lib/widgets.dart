import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Kartu dasar Gestura: permukaan putih/gelap bersih dengan border tipis dan
/// bayangan ultra-halus untuk kedalaman visual yang modern.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.color,
    this.borderColor,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final radius = BorderRadius.circular(AppRadii.card);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? p.surface,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? p.border.withValues(alpha: p.isDark ? 0.9 : 0.7),
          width: 0.9,
        ),
        boxShadow: elevated && !p.isDark
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.04),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Tombol ikon melingkar bersih untuk header dan bar atas.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 42,
    this.background,
    this.foreground,
    this.borderColor,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final Color? background;
  final Color? foreground;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final button = Material(
      color: background ?? p.surface,
      shape: CircleBorder(
        side: BorderSide(
          color: borderColor ?? p.border,
          width: 0.9,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.48, color: foreground ?? p.ink),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Tombol pil CTA penuh bergaya Navy dengan lencana panah bulat di kanan.
class PrimaryActionPill extends StatelessWidget {
  const PrimaryActionPill({
    super.key,
    required this.label,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.navyCard,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontFamily: AppText.fontFamily,
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontFamily: AppText.fontFamily,
                          color: Color(0xB8FFFFFF),
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 19,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lingkaran atau kotak membulat berisi ikon.
class IconBadge extends StatelessWidget {
  const IconBadge(
    this.icon, {
    super.key,
    this.size = 44,
    this.background,
    this.foreground,
    this.radius,
  });

  final IconData icon;
  final double size;
  final Color? background;
  final Color? foreground;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? p.primarySoft,
        shape: radius == null ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: radius == null ? null : BorderRadius.circular(radius!),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.48, color: foreground ?? p.primary),
    );
  }
}

/// Judul bagian yang bersih + aksi opsional di kanan.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppText.heading.copyWith(color: p.ink),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

enum _TagTone { custom, neutral, accent, success, danger }

/// Pil label kecil yang lembut dan adaptif terhadap tema Terang & Gelap.
class TagPill extends StatelessWidget {
  const TagPill(
    this.label, {
    super.key,
    this.foreground = Colors.white,
    this.background = AppColors.primary,
    this.icon,
  }) : _tone = _TagTone.custom;

  const TagPill.neutral(
    this.label, {
    super.key,
    this.icon,
  }) : foreground = AppColors.muted,
       background = AppColors.bg,
       _tone = _TagTone.neutral;

  const TagPill.accent(
    this.label, {
    super.key,
    this.icon,
  }) : foreground = AppColors.accentInk,
       background = AppColors.accentSoft,
       _tone = _TagTone.accent;

  const TagPill.success(
    this.label, {
    super.key,
    this.icon,
  }) : foreground = AppColors.successInk,
       background = AppColors.successSoft,
       _tone = _TagTone.success;

  const TagPill.danger(
    this.label, {
    super.key,
    this.icon,
  }) : foreground = AppColors.dangerInk,
       background = AppColors.dangerSoft,
       _tone = _TagTone.danger;

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;
  final _TagTone _tone;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final (bg, fg) = switch (_tone) {
      _TagTone.custom => (background, foreground),
      _TagTone.neutral => (p.primarySoft, p.muted),
      _TagTone.accent => (p.accentSoft, p.accentInk),
      _TagTone.success => (p.successSoft, p.successInk),
      _TagTone.danger => (p.dangerSoft, p.dangerInk),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: icon == null ? 10 : 8,
        vertical: 4.5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: AppText.fontFamily,
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

enum InfoTone { info, warning, success, danger }

/// Kotak informasi tenang di dalam layar.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.title,
    this.icon = Icons.info_outline_rounded,
    this.tone = InfoTone.info,
    this.action,
  });

  final String message;
  final String? title;
  final IconData icon;
  final InfoTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final (background, foreground) = switch (tone) {
      InfoTone.info => (p.primarySoft, p.primary),
      InfoTone.warning => (p.accentSoft, p.accentInk),
      InfoTone.success => (p.successSoft, p.successInk),
      InfoTone.danger => (p.dangerSoft, p.dangerInk),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      fontFamily: AppText.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  message,
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    fontSize: 12.5,
                    height: 1.48,
                    color: foreground,
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(height: 6),
                  Align(alignment: Alignment.centerRight, child: action!),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Keadaan kosong: ikon, judul, penjelasan, dan aksi opsional.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconBadge(icon, size: 60, background: p.primarySoft),
          const SizedBox(height: AppSpacing.lg),
          Text(title, textAlign: TextAlign.center, style: AppText.heading),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(fontSize: 13.5, color: p.muted),
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.lg),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Kartu angka ringkas untuk dasbor admin & ringkasan.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.hint,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon, size: 32, radius: 10),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: AppText.title.copyWith(fontSize: 22),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(label, style: AppText.label.copyWith(color: p.muted)),
          if (hint != null)
            Text(hint!, style: AppText.caption.copyWith(color: p.muted)),
        ],
      ),
    );
  }
}

/// Huruf penanda untuk sebuah kata.
String wordMonogram(String word) {
  final trimmed = word.trim();
  if (trimmed.isEmpty) return '?';
  final parts = trimmed.split(RegExp(r'\s+'));
  final source = parts.length > 1 && parts.first.toUpperCase() == 'HURUF'
      ? parts.last
      : trimmed;
  return source.characters.first.toUpperCase();
}

/// Kotak kecil sebagai penanda kosakata di daftar kamus & riwayat.
class RingThumb extends StatelessWidget {
  const RingThumb({super.key, this.size = 46, this.label, this.imageUrl = ''});
  final double size;
  final String? label;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final trimmedUrl = imageUrl.trim();
    if (trimmedUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: size,
          height: size,
          child: SignImageView(
            imageUrl: trimmedUrl,
            fit: BoxFit.cover,
            fallbackLabel: label ?? '?',
          ),
        ),
      );
    }

    final labelText = label;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: labelText == null
          ? Container(
              width: size * 0.44,
              height: size * 0.44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: p.primary, width: 2.2),
              ),
            )
          : Text(
              labelText,
              style: TextStyle(
                fontFamily: AppText.fontFamily,
                fontSize: size * 0.36,
                fontWeight: FontWeight.w700,
                color: p.primary,
              ),
            ),
    );
  }
}

/// Penampil gambar isyarat statis (hanya gambar — tanpa video).
class SignImageView extends StatelessWidget {
  const SignImageView({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.contain,
    this.fallbackLabel = '',
  });

  final String imageUrl;
  final BoxFit fit;
  final String fallbackLabel;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final url = imageUrl.trim();

    Widget fallback() => Container(
      color: p.primarySoft,
      alignment: Alignment.center,
      child: fallbackLabel.isNotEmpty
          ? Text(
              fallbackLabel,
              style: TextStyle(
                fontFamily: AppText.fontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: p.primary,
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.image_not_supported_outlined, color: p.muted),
                const SizedBox(height: 6),
                Text(
                  'Gambar tidak dapat dimuat',
                  style: AppText.caption.copyWith(color: p.muted),
                ),
              ],
            ),
    );

    if (url.isEmpty) return fallback();

    if (url.startsWith('data:image/')) {
      final bytes = _decodeDataUri(url);
      if (bytes == null) return fallback();
      return Image.memory(
        bytes,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback(),
      );
    }

    if (url.startsWith('assets/')) {
      return Image.asset(
        url,
        fit: fit,
        errorBuilder: (_, _, _) => fallback(),
      );
    }

    return Image.network(
      url,
      fit: fit,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          color: p.primarySoft,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (_, _, _) => fallback(),
    );
  }

  static Uint8List? _decodeDataUri(String uri) {
    final comma = uri.indexOf(',');
    if (comma == -1) return null;
    try {
      return base64Decode(uri.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }
}

/// Pil kategori yang tenang dan jelas.
class CategoryPill extends StatelessWidget {
  const CategoryPill(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: AppText.fontFamily,
          color: p.primary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Lingkaran logo Gestura.
class LogoBadge extends StatelessWidget {
  const LogoBadge({
    super.key,
    this.size = 80,
    this.background,
    this.foreground,
  });

  final double size;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background,
        gradient: background == null
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.primaryDeep],
              )
            : null,
      ),
      alignment: Alignment.center,
      child: Text(
        'G',
        style: TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
          color: foreground ?? Colors.white,
        ),
      ),
    );
  }
}

/// Label kecil di atas isian / bagian konten.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: AppText.label.copyWith(color: p.muted)),
    );
  }
}
