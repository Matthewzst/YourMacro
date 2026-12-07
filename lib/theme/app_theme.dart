import 'package:flutter/material.dart';

class AppColors {
  static const Color primeColor = Color(0xFFC4103B);
  static const Color primeAccent = Color(0xFFE11D48);
  static const Color primeDark = Color(0xFF9F0A2F);

  static const Color background = Color(0xFF121215);
  static const Color surface = Color(0xFF1C1C22);
  static const Color surfaceElevated = Color(0xFF24242C);
  static const Color border = Color(0xFF2C2C36);

  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xFF8E8E9E);

  static const Color caloriesColor = Color(0xFFE11D48);
  static const Color proteinColor = Color(0xFFE11D48);
  static const Color carbsColor = Color(0xFFF59E0B);
  static const Color fatsColor = Color(0xFF22C55E);

  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
}

class AppPalette {
  final bool isDark;
  final Color bg;
  final Color authBg;
  final Color card;
  final Color cardMuted;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color ringTrack;
  final Color accentTint;
  final Color navBg;

  const AppPalette({
    required this.isDark,
    required this.bg,
    required this.authBg,
    required this.card,
    required this.cardMuted,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.ringTrack,
    required this.accentTint,
    required this.navBg,
  });

  static AppPalette of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? dark : light;
  }

  static const AppPalette dark = AppPalette(
    isDark: true,
    bg: Color(0xFF121215),
    authBg: Color(0xFF161619),
    card: Color(0xFF1C1C22),
    cardMuted: Color(0xFF25252E),
    border: Color(0xFF2C2C36),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFF8E8E9E),
    ringTrack: Color(0xFF2A2A34),
    accentTint: Color(0x24E11D48),
    navBg: Color(0xFF18181D),
  );

  static const AppPalette light = AppPalette(
    isDark: false,
    bg: Color(0xFFF5F5F8),
    authBg: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    cardMuted: Color(0xFFF0F0F5),
    border: Color(0xFFE6E6EE),
    textPrimary: Color(0xFF151519),
    textSecondary: Color(0xFF6E6E7C),
    ringTrack: Color(0xFFEAEAF1),
    accentTint: Color(0x18C4103B),
    navBg: Color(0xFFFFFFFF),
  );
}

class AppTheme {
  static ThemeData get darkTheme => _build(AppPalette.dark, Brightness.dark);
  static ThemeData get lightTheme => _build(AppPalette.light, Brightness.light);

  static ThemeData _build(AppPalette p, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: p.bg,
      primaryColor: AppColors.primeColor,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: AppColors.primeAccent,
        onPrimary: Colors.white,
        secondary: AppColors.primeColor,
        onSecondary: Colors.white,
        error: const Color(0xFFEF4444),
        onError: Colors.white,
        surface: p.card,
        onSurface: p.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: p.isDark ? 0 : 0.5,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primeColor,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.cardMuted,
        labelStyle: TextStyle(color: p.textSecondary, fontSize: 13),
        hintStyle: TextStyle(color: p.textSecondary, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primeAccent, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primeColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          side: BorderSide(color: p.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.cardMuted,
        selectedColor: AppColors.primeColor,
        labelStyle: TextStyle(
          color: p.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.isDark ? const Color(0xFF282832) : const Color(0xFF1C1C22),
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1),
    );
  }
}
