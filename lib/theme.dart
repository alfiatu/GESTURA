import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Palet warna Gestura — "Cobalt & Bone".
///
/// Satu warna aksi ([primary]) dan satu warna sinyal ([accent]). [accent]
/// dipakai khusus untuk penanda yang harus segera terlihat: MODE DEMO,
/// peringatan, dan aksi hapus. Jangan pakai [accent] untuk hiasan, karena
/// fungsinya sebagai sinyal akan melemah.
class AppColors {
  // Aksi utama
  static const primary = Color(0xFF2D4EF5);
  static const primaryDeep = Color(0xFF1E33C4);
  static const primarySoft = Color(0xFFE6EAFF);
  static const primaryEdge = Color(0xFFC7D0FF);

  // Sinyal (demo / peringatan / hapus)
  static const accent = Color(0xFFFF6B2C);
  static const accentSoft = Color(0xFFFFEDE3);

  // Netral
  static const bg = Color(0xFFF7F6F3);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF14161A);
  static const muted = Color(0xFF5F6672);
  static const border = Color(0xFFE6E3DC);

  // Status
  static const danger = Color(0xFFCF3A2C);
  static const dangerSoft = Color(0xFFFBE6E2);
  static const success = Color(0xFF12A150);
  static const successSoft = Color(0xFFE3F7EC);

  // Varian teks di atas latar lembut, dijaga ≥ 4.5:1.
  static const accentInk = Color(0xFFA83E0C);
  static const successInk = Color(0xFF0A7A3C);
  static const dangerInk = Color(0xFFB02A1E);

  // Layar kamera (sengaja gelap: pratinjau butuh latar gelap)
  static const cameraBg = Color(0xFF0E1014);
  static const cameraSurface = Color(0xFF171A1F);
  static const cameraBorder = Color(0x1FFFFFFF); // putih 12%

  /// Varian primer untuk konten di atas latar gelap (skeleton, bar).
  static const primaryOnDark = Color(0xFF8B99FF);
}

/// Radius sudut. Satu nilai per jenis elemen, agar bentuk konsisten.
class AppRadii {
  const AppRadii._();

  static const card = 16.0;
  static const chip = 12.0;
  static const button = 14.0;
  static const field = 14.0;
  static const sheet = 24.0;
  static const pill = 999.0;
}

/// Jarak mengikuti grid 8pt.
class AppSpacing {
  const AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;

  /// Padding kiri-kanan standar untuk isi layar.
  static const screen = 20.0;
}

/// Skala tipografi. Semua gaya sudah memuat [fontFamily] karena TextStyle
/// yang dipasang langsung ke AppBar / tombol tidak mewarisi font dari tema.
class AppText {
  const AppText._();

  static const fontFamily = 'PlusJakartaSans';

  static const display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    height: 1.15,
    letterSpacing: -0.6,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
  );

  static const title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    height: 1.25,
    letterSpacing: -0.4,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
  );

  static const heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    height: 1.3,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static const body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    height: 1.5,
    fontWeight: FontWeight.w400,
    color: AppColors.ink,
  );

  static const bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    height: 1.5,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );

  static const label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 1.3,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w600,
    color: AppColors.muted,
  );

  static const caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: AppColors.muted,
  );

  static const overline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    height: 1.3,
    letterSpacing: 0.8,
    fontWeight: FontWeight.w800,
    color: AppColors.muted,
  );

  /// Varian untuk konten di atas latar gelap (layar kamera).
  static const onDark = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w500,
    color: Color(0xFFE7E9EE),
  );

  static const onDarkMuted = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: Color(0xFF9AA3B2),
  );
}

ThemeData buildAppTheme() {
  OutlineInputBorder outline(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.field),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  const buttonText = TextStyle(
    fontFamily: AppText.fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
  );

  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    onSecondary: Colors.white,
    error: AppColors.danger,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    fontFamily: AppText.fontFamily,
    scaffoldBackgroundColor: AppColors.bg,
  );

  return base.copyWith(
    // AppBar terang: latar bone, judul ink. Ini perubahan terbesar dibanding
    // versi lama yang memakai bar teal pekat.
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        fontFamily: AppText.fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: AppColors.ink,
      ),
      iconTheme: IconThemeData(color: AppColors.ink),
      actionsIconTheme: IconThemeData(color: AppColors.ink),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.primaryEdge,
        disabledForegroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
        textStyle: buttonText,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        backgroundColor: Colors.transparent,
        minimumSize: const Size(64, 52),
        side: const BorderSide(color: AppColors.primaryEdge, width: 1.4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: buttonText.copyWith(fontSize: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: AppText.body.copyWith(color: AppColors.muted),
      labelStyle: AppText.label,
      errorStyle: const TextStyle(
        fontFamily: AppText.fontFamily,
        color: AppColors.danger,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      border: outline(AppColors.border),
      enabledBorder: outline(AppColors.border),
      focusedBorder: outline(AppColors.primary, 1.6),
      errorBorder: outline(AppColors.danger, 1.4),
      focusedErrorBorder: outline(AppColors.danger, 1.6),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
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
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.primarySoft,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? AppColors.primary : AppColors.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 24,
          color: selected ? AppColors.primary : AppColors.muted,
        );
      }),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.muted,
      textColor: AppColors.ink,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      textStyle: AppText.body.copyWith(fontSize: 14),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
    ),
  );
}
