import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Palet warna Gestura — "Midnight Navy & Soft Ice" (Terang) dan
/// "Deep Navy Slate" (Gelap).
///
/// Terinspirasi dari antarmuka modern beraksen biru laut gelap (#0D1F38),
/// kontainer biru es lembut (#EAF1F9), dan kartu putih bersih (#FFFFFF)
/// dengan sudut membulat lembut yang nyaman di mata.
class AppColors {
  // Aksi & permukaan primer (Midnight Navy)
  static const primary = Color(0xFF0D1F38);
  static const primaryDeep = Color(0xFF081426);
  static const primarySoft = Color(0xFFEAF1F9);
  static const primaryEdge = Color(0xFFD0DFEF);
  static const blueAccent = Color(0xFF336699);

  // Sinyal sekunder lembut
  static const accent = Color(0xFFD97A4A);
  static const accentSoft = Color(0xFFFCF0E8);

  // Netral (mode terang)
  static const bg = Color(0xFFF4F7FB);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF101D2E);
  static const muted = Color(0xFF6B7888);
  static const border = Color(0xFFE4ECF4);

  // Status
  static const danger = Color(0xFFC54B4B);
  static const dangerSoft = Color(0xFFFCECEC);
  static const success = Color(0xFF288463);
  static const successSoft = Color(0xFFE8F5F0);

  // Varian teks di atas latar lembut, dijaga ≥ 4.5:1.
  static const accentInk = Color(0xFF9E4F27);
  static const successInk = Color(0xFF1C6249);
  static const dangerInk = Color(0xFF993535);

  // Layar kamera (selalu gelap)
  static const cameraBg = Color(0xFF0A1422);
  static const cameraSurface = Color(0xFF132236);
  static const cameraBorder = Color(0x1FFFFFFF);

  /// Varian biru lembut untuk elemen di atas latar gelap.
  static const primaryOnDark = Color(0xFF7CAEE8);
}

/// Palet adaptif untuk mode Terang dan Gelap.
class AppPalette {
  const AppPalette({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.border,
    required this.primary,
    required this.primaryDeep,
    required this.primarySoft,
    required this.primaryEdge,
    required this.navyCard,
    required this.accentSoft,
    required this.accentInk,
    required this.successSoft,
    required this.successInk,
    required this.dangerSoft,
    required this.dangerInk,
  });

  final bool isDark;
  final Color bg;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color border;
  final Color primary;
  final Color primaryDeep;
  final Color primarySoft;
  final Color primaryEdge;
  final Color navyCard;
  final Color accentSoft;
  final Color accentInk;
  final Color successSoft;
  final Color successInk;
  final Color dangerSoft;
  final Color dangerInk;

  static const light = AppPalette(
    isDark: false,
    bg: AppColors.bg,
    surface: AppColors.surface,
    ink: AppColors.ink,
    muted: AppColors.muted,
    border: AppColors.border,
    primary: AppColors.primary,
    primaryDeep: AppColors.primaryDeep,
    primarySoft: AppColors.primarySoft,
    primaryEdge: AppColors.primaryEdge,
    navyCard: AppColors.primary,
    accentSoft: AppColors.accentSoft,
    accentInk: AppColors.accentInk,
    successSoft: AppColors.successSoft,
    successInk: AppColors.successInk,
    dangerSoft: AppColors.dangerSoft,
    dangerInk: AppColors.dangerInk,
  );

  static const dark = AppPalette(
    isDark: true,
    bg: Color(0xFF0A121D),
    surface: Color(0xFF121E2E),
    ink: Color(0xFFECF1F7),
    muted: Color(0xFF93A3B8),
    border: Color(0xFF203047),
    primary: Color(0xFF7BAEE8),
    primaryDeep: Color(0xFF172C47),
    primarySoft: Color(0xFF18273B),
    primaryEdge: Color(0xFF2B415F),
    navyCard: Color(0xFF152842),
    accentSoft: Color(0xFF33231A),
    accentInk: Color(0xFFECA982),
    successSoft: Color(0xFF152D25),
    successInk: Color(0xFF72CFA8),
    dangerSoft: Color(0xFF351D1F),
    dangerInk: Color(0xFFE79595),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Radius sudut membulat lembut ala desain modern.
class AppRadii {
  const AppRadii._();

  static const card = 20.0;
  static const chip = 14.0;
  static const button = 16.0;
  static const field = 16.0;
  static const sheet = 26.0;
  static const pill = 999.0;
}

/// Grid jarak 8pt yang lega.
class AppSpacing {
  const AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 22.0;
  static const xxl = 28.0;

  /// Padding kiri-kanan standar untuk isi layar.
  static const screen = 20.0;
}

/// Skala tipografi rapi. Warna teks utama mewarisi tema aktif (Terang / Gelap).
class AppText {
  const AppText._();

  static const fontFamily = 'PlusJakartaSans';

  static const display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    height: 1.18,
    letterSpacing: -0.5,
    fontWeight: FontWeight.w700,
  );

  static const title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    height: 1.25,
    letterSpacing: -0.4,
    fontWeight: FontWeight.w700,
  );

  static const heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16.5,
    height: 1.32,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w700,
  );

  static const body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    height: 1.55,
    fontWeight: FontWeight.w400,
  );

  static const bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    height: 1.42,
    fontWeight: FontWeight.w600,
  );

  static const label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    height: 1.35,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w600,
    color: Color(0xFF6B7888),
  );

  static const caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: Color(0xFF6B7888),
  );

  static const overline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    height: 1.3,
    letterSpacing: 0.8,
    fontWeight: FontWeight.w700,
    color: Color(0xFF6B7888),
  );

  /// Varian untuk konten di atas latar gelap (layar kamera & layar penuh).
  static const onDark = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13.5,
    height: 1.45,
    fontWeight: FontWeight.w500,
    color: Color(0xFFE8EEF5),
  );

  static const onDarkMuted = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11.5,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: Color(0xFF93A3B8),
  );
}

ThemeData buildAppTheme() => _buildTheme(AppPalette.light);

ThemeData buildDarkAppTheme() => _buildTheme(AppPalette.dark);

ThemeData _buildTheme(AppPalette p) {
  OutlineInputBorder outline(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.field),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  const buttonText = TextStyle(
    fontFamily: AppText.fontFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );

  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: p.isDark ? Brightness.dark : Brightness.light,
    primary: p.primary,
    onPrimary: p.isDark ? const Color(0xFF0A121D) : Colors.white,
    secondary: AppColors.blueAccent,
    onSecondary: Colors.white,
    error: AppColors.danger,
    surface: p.surface,
    onSurface: p.ink,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: p.isDark ? Brightness.dark : Brightness.light,
    colorScheme: colorScheme,
    fontFamily: AppText.fontFamily,
    scaffoldBackgroundColor: p.bg,
  );

  final textTheme = base.textTheme.copyWith(
    displaySmall: AppText.display.copyWith(color: p.ink),
    headlineSmall: AppText.title.copyWith(color: p.ink),
    titleMedium: AppText.heading.copyWith(color: p.ink),
    bodyLarge: AppText.body.copyWith(color: p.ink),
    bodyMedium: AppText.body.copyWith(color: p.ink),
    bodySmall: AppText.caption.copyWith(color: p.muted),
    labelLarge: buttonText,
    labelMedium: AppText.label.copyWith(color: p.muted),
  );

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle:
          p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        fontFamily: AppText.fontFamily,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: p.ink,
      ),
      iconTheme: IconThemeData(color: p.ink),
      actionsIconTheme: IconThemeData(color: p.ink),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: p.primaryEdge,
        disabledForegroundColor: Colors.white70,
        elevation: 0,
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        textStyle: buttonText,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primary,
        backgroundColor: Colors.transparent,
        minimumSize: const Size(64, 48),
        side: BorderSide(color: p.primaryEdge, width: 1.2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.isDark ? p.primary : AppColors.blueAccent,
        textStyle: buttonText.copyWith(fontSize: 13.5),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: AppText.body.copyWith(color: p.muted, fontSize: 14),
      labelStyle: AppText.label.copyWith(color: p.muted),
      errorStyle: TextStyle(
        fontFamily: AppText.fontFamily,
        color: p.dangerInk,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      border: outline(p.border),
      enabledBorder: outline(p.border),
      focusedBorder: outline(p.primary, 1.5),
      errorBorder: outline(AppColors.danger, 1.3),
      focusedErrorBorder: outline(AppColors.danger, 1.5),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor:
          p.isDark ? const Color(0xFF1F3148) : AppColors.primary,
      contentTextStyle: const TextStyle(
        fontFamily: AppText.fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: p.border,
      thickness: 0.9,
      space: 1,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.muted,
      textColor: p.ink,
      titleTextStyle: AppText.bodyStrong.copyWith(color: p.ink),
      subtitleTextStyle: AppText.caption.copyWith(color: p.muted),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      textStyle: AppText.body.copyWith(fontSize: 14, color: p.ink),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.primary,
    ),
  );
}
