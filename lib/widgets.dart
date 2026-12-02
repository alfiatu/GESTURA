import 'package:flutter/material.dart';

import 'theme.dart';

/// Kartu dasar Gestura: permukaan putih, border tipis, radius 16.
///
/// Tanpa bayangan dekoratif. Kedalaman dibentuk oleh border dan warna latar,
/// bukan blur, supaya layar tetap ringan dirender.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.color = AppColors.surface,
    this.borderColor = AppColors.border,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;

  /// Menambahkan bayangan 4% untuk kartu yang perlu menonjol dari latar.
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.card);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        border: Border.all(color: borderColor),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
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

/// Lingkaran berisi ikon. Dipakai untuk ikon menu, header, dan statistik.
class IconBadge extends StatelessWidget {
  const IconBadge(
    this.icon, {
    super.key,
    this.size = 44,
    this.background = AppColors.primarySoft,
    this.foreground = AppColors.primary,
    this.radius,
  });

  final IconData icon;
  final double size;
  final Color background;
  final Color foreground;

  /// Bila diisi, bentuk menjadi kotak membulat, bukan lingkaran.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        shape: radius == null ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: radius == null ? null : BorderRadius.circular(radius!),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.5, color: foreground),
    );
  }
}

/// Judul bagian: label kecil huruf besar + aksi opsional di kanan.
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
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(title.toUpperCase(), style: AppText.overline),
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

/// Pil label kecil. Warna bisa diatur, atau pakai varian siap pakai.
class TagPill extends StatelessWidget {
  const TagPill(
    this.label, {
    super.key,
    this.foreground = Colors.white,
    this.background = AppColors.primary,
    this.icon,
  });

  /// Varian netral untuk label biasa (mis. kategori).
  const TagPill.neutral(
    this.label, {
    super.key,
    this.icon,
  }) : foreground = AppColors.muted,
       background = AppColors.bg;

  /// Varian peringatan/sinyal (mis. MODE DEMO).
  const TagPill.accent(
    this.label, {
    super.key,
    this.icon,
  }) : foreground = AppColors.accentInk,
       background = AppColors.accentSoft;

  const TagPill.success(
    this.label, {
    super.key,
    this.icon,
  }) : foreground = AppColors.successInk,
       background = AppColors.successSoft;

  const TagPill.danger(
    this.label, {
    super.key,
    this.icon,
  }) : foreground = AppColors.dangerInk,
       background = AppColors.dangerSoft;

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: icon == null ? 10 : 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: AppText.fontFamily,
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

enum InfoTone { info, warning, success, danger }

/// Kotak informasi di dalam layar: catatan mode demo, petunjuk, atau error.
///
/// Satu komponen untuk semua nada, supaya banner di layar berbeda tidak
/// pelan-pelan berbeda gaya.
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
    final (background, foreground) = switch (tone) {
      InfoTone.info => (AppColors.primarySoft, AppColors.primary),
      InfoTone.warning => (AppColors.accentSoft, AppColors.accentInk),
      InfoTone.success => (AppColors.successSoft, AppColors.successInk),
      InfoTone.danger => (AppColors.dangerSoft, AppColors.dangerInk),
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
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
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: foreground,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  message,
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    fontSize: 12,
                    height: 1.45,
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
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconBadge(icon, size: 64, background: AppColors.bg),
          const SizedBox(height: AppSpacing.lg),
          Text(title, textAlign: TextAlign.center, style: AppText.heading),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(fontSize: 13, color: AppColors.muted),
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

/// Kartu angka ringkas untuk dasbor admin.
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
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon, size: 32, radius: 10),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: AppText.title.copyWith(fontSize: 24),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(label, style: AppText.label),
          if (hint != null) Text(hint!, style: AppText.caption),
        ],
      ),
    );
  }
}

/// Huruf penanda untuk sebuah kata.
///
/// Riwayat kamera memakai format "HURUF A", jadi huruf terakhir yang dipakai
/// agar badge menampilkan huruf isyarat, bukan huruf H.
String wordMonogram(String word) {
  final trimmed = word.trim();
  if (trimmed.isEmpty) return '?';
  final parts = trimmed.split(RegExp(r'\s+'));
  final source = parts.length > 1 && parts.first.toUpperCase() == 'HURUF'
      ? parts.last
      : trimmed;
  return source.characters.first.toUpperCase();
}

/// Kotak kecil sebagai penanda kosakata.
///
/// Tanpa [label] tampil sebagai lingkaran (placeholder gambar gerakan). Bila
/// [label] diisi, huruf pertama kata ditampilkan agar daftar lebih mudah
/// dipindai tanpa memuat gambar.
class RingThumb extends StatelessWidget {
  const RingThumb({super.key, this.size = 48, this.label});
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final label = this.label;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: label == null
          ? Container(
              width: size * 0.44,
              height: size * 0.44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary, width: 2.5),
              ),
            )
          : Text(
              label,
              style: TextStyle(
                fontFamily: AppText.fontFamily,
                fontSize: size * 0.36,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
    );
  }
}

/// Area gambar / video gerakan dengan tombol play.
class MediaPlaceholder extends StatelessWidget {
  const MediaPlaceholder({
    super.key,
    required this.caption,
    this.height = 190,
    this.showPlay = true,
  });

  final String caption;
  final double height;
  final bool showPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface,
              border: Border.all(color: AppColors.primaryEdge, width: 2),
            ),
            alignment: Alignment.center,
            child: showPlay
                ? Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  )
                : null,
          ),
          Positioned(
            bottom: 12,
            child: Text(caption, style: AppText.caption),
          ),
        ],
      ),
    );
  }
}

/// Pil kategori yang menonjol (dipakai di detail kata dan profil).
class CategoryPill extends StatelessWidget {
  const CategoryPill(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: AppText.fontFamily,
          color: AppColors.primary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Lingkaran logo Gestura. Memakai gradien primer bila warna tidak ditentukan.
class LogoBadge extends StatelessWidget {
  const LogoBadge({
    super.key,
    this.size = 80,
    this.background,
    this.foreground,
  });

  final double size;

  /// Bila diisi, latar memakai warna solid; bila null, memakai gradien.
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
          fontWeight: FontWeight.w800,
          letterSpacing: -1,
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: AppText.label),
    );
  }
}

/// Kotak dengan border putus-putus (area unggah gambar / video).
class DashedBox extends StatelessWidget {
  const DashedBox({
    super.key,
    required this.child,
    this.onTap,
    this.height = 130,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.card),
      onTap: onTap,
      child: CustomPaint(
        painter: _DashedPainter(color: AppColors.primaryEdge),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: child,
        ),
      ),
    );
  }
}

class _DashedPainter extends CustomPainter {
  _DashedPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(AppRadii.card),
        ),
      );
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 7), paint);
        distance += 12;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPainter old) => old.color != color;
}
