import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

/// Central colour palette for DESI DANGAL.
abstract final class AppColors {
  static const Color ink = Color(0xFF14100E);
  static const Color inkSoft = Color(0xFF211A16);
  static const Color panel = Color(0xFF2B211B);
  static const Color panelLight = Color(0xFF3A2C23);
  static const Color cream = Color(0xFFFFF6E9);
  static const Color creamDim = Color(0xFFD8C7B2);
  static const Color orange = Color(0xFFFF7A1A);
  static const Color yellow = Color(0xFFFFC53D);
  static const Color teal = Color(0xFF19C2B8);
  static const Color red = Color(0xFFE63B2E);
  static const Color green = Color(0xFF58C94C);
}

/// Dark, chunky, poster-like game theme (Material 3).
abstract final class AppTheme {
  static ThemeData get dark {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: AppColors.orange,
      brightness: Brightness.dark,
    ).copyWith(
      surface: AppColors.inkSoft,
      onSurface: AppColors.cream,
      primary: AppColors.orange,
      onPrimary: AppColors.ink,
      secondary: AppColors.teal,
      onSecondary: AppColors.ink,
      error: AppColors.red,
    );

    final TextTheme body = GoogleFonts.dmSansTextTheme(
      ThemeData(brightness: Brightness.dark).textTheme,
    ).apply(bodyColor: AppColors.cream, displayColor: AppColors.cream);

    final String displayFamily = GoogleFonts.archivoBlack().fontFamily ?? "sans-serif";
    final TextTheme textTheme = body.copyWith(
      displayLarge: body.displayLarge?.copyWith(
        fontFamily: displayFamily,
        fontSize: 64,
        height: 0.95,
        letterSpacing: 1,
        color: AppColors.cream,
      ),
      displayMedium: body.displayMedium?.copyWith(
        fontFamily: displayFamily,
        fontSize: 42,
        height: 1,
        letterSpacing: 0.5,
        color: AppColors.cream,
      ),
      headlineMedium: body.headlineMedium?.copyWith(
        fontFamily: displayFamily,
        fontSize: 26,
        color: AppColors.cream,
      ),
      headlineSmall: body.headlineSmall?.copyWith(
        fontFamily: displayFamily,
        fontSize: 20,
        color: AppColors.cream,
      ),
      titleLarge: body.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium: body.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodyMedium: body.bodyMedium?.copyWith(fontSize: 15, height: 1.35),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.inkSoft,
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.inkSoft,
        foregroundColor: AppColors.cream,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: AppColors.cream.withValues(alpha: 0.12)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.orange,
          foregroundColor: AppColors.ink,
          disabledBackgroundColor: AppColors.panelLight,
          disabledForegroundColor: AppColors.creamDim,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 0.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.ink, width: 2),
          ),
          elevation: 4,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.cream,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          side: BorderSide(color: AppColors.cream.withValues(alpha: 0.45), width: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.teal,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.panel,
        selectedColor: AppColors.orange,
        labelStyle: const TextStyle(color: AppColors.cream, fontWeight: FontWeight.w700),
        secondaryLabelStyle: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w900),
        side: BorderSide(color: AppColors.cream.withValues(alpha: 0.25)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.orange,
        thumbColor: AppColors.yellow,
        inactiveTrackColor: AppColors.panelLight,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll<Color>(AppColors.cream),
        trackColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.selected) ? AppColors.teal : AppColors.panelLight,
        ),
      ),
      dividerTheme: DividerThemeData(color: AppColors.cream.withValues(alpha: 0.14)),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.panelLight,
        contentTextStyle: TextStyle(color: AppColors.cream, fontWeight: FontWeight.w700),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
