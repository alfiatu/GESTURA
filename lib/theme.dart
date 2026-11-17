import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Warna utama aplikasi BISINDO Translate.
class AppColors {
  static const teal = Color(0xFF0E7C86);
  static const tealDark = Color(0xFF0B5B63);
  static const tealLight = Color(0xFFE0EEF0);
  static const tealSoft = Color(0xFFCFE5E8);
  static const orange = Color(0xFFF4A340);
  static const bg = Color(0xFFF2F6F7);
  static const ink = Color(0xFF1B2A2D);
  static const muted = Color(0xFF6B7B7F);
  static const border = Color(0xFFDCE6E8);
  static const danger = Color(0xFFD9483F);
  static const dangerSoft = Color(0xFFFBE4E2);
  static const cameraBg = Color(0xFF151C1E);
  static const cameraSurface = Color(0xFF2A3437);
}

ThemeData buildAppTheme() {
  OutlineInputBorder border(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      primary: AppColors.teal,
      secondary: AppColors.orange,
      error: AppColors.danger,
    ),
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.teal,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.teal,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.teal,
        minimumSize: const Size(64, 52),
        side: const BorderSide(color: AppColors.teal, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: AppColors.muted),
      errorStyle: const TextStyle(color: AppColors.danger, fontSize: 12),
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.teal, 1.6),
      errorBorder: border(AppColors.danger, 1.6),
      focusedErrorBorder: border(AppColors.danger, 1.6),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.tealLight,
      elevation: 8,
      height: 68,
    ),
  );
}
