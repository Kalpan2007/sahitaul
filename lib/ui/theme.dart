import 'package:flutter/material.dart';

import '../core/scale_check.dart';

/// Brand colours from the concept video, plus the PRD §9 verdict colours.
class AppColors {
  AppColors._();

  static const marketYellow = Color(0xFFF7B80C);
  static const deepGreen = Color(0xFF0E4A38);
  static const deepGreenLight = Color(0xFF1B6B53);
  static const cream = Color(0xFFFFF4DC);
  static const creamDark = Color(0xFFF3E3BD);
  static const tomato = Color(0xFFD4321C);

  static const ink = Color(0xFF1E2A24);
  static const inkMuted = Color(0xFF5A685F);
  static const card = Colors.white;
  static const line = Color(0xFFE8DCC0);

  // PRD §9: always shown with the word, never colour alone.
  static const verdictGreen = Color(0xFF16A34A);
  static const verdictYellow = Color(0xFFD97706);
  static const verdictRed = Color(0xFFDC2626);

  static Color verdict(ScaleStatus s) => switch (s) {
    ScaleStatus.green => verdictGreen,
    ScaleStatus.yellow => verdictYellow,
    ScaleStatus.red => verdictRed,
  };

  static Color verdictTint(ScaleStatus s) => switch (s) {
    ScaleStatus.green => const Color(0xFFE6F6EC),
    ScaleStatus.yellow => const Color(0xFFFDF1E1),
    ScaleStatus.red => const Color(0xFFFDE8E8),
  };
}

class AppSpace {
  AppSpace._();
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const xl = 32.0;
  static const radius = 20.0;
  static const radiusSmall = 14.0;

  /// Minimum height for the one main button on each screen.
  static const mainButtonHeight = 60.0;
}

const String appFont = 'Baloo2';

/// Big weight/rupee numbers.
const TextStyle bigNumberStyle = TextStyle(
  fontFamily: appFont,
  fontSize: 48,
  height: 1.05,
  fontWeight: FontWeight.w800,
  color: AppColors.ink,
  fontFeatures: [FontFeature.tabularFigures()],
);

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.deepGreen,
    primary: AppColors.deepGreen,
    onPrimary: Colors.white,
    secondary: AppColors.marketYellow,
    onSecondary: AppColors.ink,
    error: AppColors.tomato,
    surface: AppColors.cream,
    onSurface: AppColors.ink,
  );

  const base = TextTheme(
    displayLarge: TextStyle(fontSize: 56, fontWeight: FontWeight.w800),
    displayMedium: TextStyle(fontSize: 44, fontWeight: FontWeight.w800),
    displaySmall: TextStyle(fontSize: 36, fontWeight: FontWeight.w700),
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
    headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
    titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
    titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    titleSmall: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    bodyLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w400),
    bodyMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
    bodySmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
    labelLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    labelMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    labelSmall: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
  );
  final text = base.apply(
    fontFamily: appFont,
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  );

  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: appFont,
    textTheme: text,
    scaffoldBackgroundColor: AppColors.cream,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.cream,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpace.radius),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.deepGreen,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.creamDark,
        disabledForegroundColor: AppColors.inkMuted,
        minimumSize: const Size(64, AppSpace.mainButtonHeight),
        textStyle: text.labelLarge,
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.deepGreen,
        minimumSize: const Size(64, 52),
        side: const BorderSide(color: AppColors.deepGreen, width: 1.5),
        textStyle: text.labelMedium,
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.deepGreen,
        minimumSize: const Size(48, 48),
        textStyle: text.labelMedium,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.marketYellow,
      side: const BorderSide(color: AppColors.line),
      labelStyle: text.labelMedium,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: shape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        borderSide: const BorderSide(color: AppColors.deepGreen, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.deepGreen,
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
      shape: shape,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.deepGreen,
      unselectedLabelColor: AppColors.inkMuted,
      indicatorColor: AppColors.marketYellow,
      labelStyle: text.labelMedium,
    ),
  );
}
