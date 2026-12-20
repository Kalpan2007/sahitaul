import 'package:flutter/material.dart';

import '../core/scale_check.dart';

/// "Bazaar Bright" theme: Hindi-first market warmth with sunlight-level
/// contrast. Each colour has one job:
/// - ink: text, 2 px borders and the main button
/// - marketYellow (marigold): the phone test weight, and accent text on ink
/// - deepGreen (teal): logo, links and small brand icons only
/// - verdict colours: scale results only, always with icon and word
class AppColors {
  AppColors._();

  static const marketYellow = Color(0xFFF5B300);
  static const deepGreen = Color(0xFF0B5E52);
  static const deepGreenLight = Color(0xFF1F7A6C);
  static const cream = Color(0xFFFFF8EC);
  static const creamDark = Color(0xFFEFE3CC);
  static const tomato = Color(0xFFB00020);

  static const ink = Color(0xFF0B1F1E);
  static const inkMuted = Color(0xFF3D4A48);
  static const card = Colors.white;
  static const line = Color(0xFFE8DCC0);

  // PRD §9: always shown with the word, never colour alone.
  // Dark enough for white text at 7:1 on a solid banner.
  static const verdictGreen = Color(0xFF0A5C27);
  static const verdictYellow = Color(0xFF9A3412);
  static const verdictRed = Color(0xFFB00020);

  /// Bright green for marks drawn over the dark camera preview, where
  /// verdictGreen would disappear.
  static const liveGreen = Color(0xFF4ADE80);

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
  static const radius = 16.0;
  static const radiusSmall = 12.0;

  /// Minimum height for the one main button on each screen.
  static const mainButtonHeight = 60.0;
}

/// Titles (Hindi and Latin).
const String appFont = 'Baloo2';

/// Body text and labels (Hindi and Latin).
const String bodyFont = 'Hind';

/// Every number: 1/7 and 0/8 can't be confused. Has no Devanagari or ₹,
/// so those fall back to Hind.
const String numberFont = 'AtkinsonHyperlegible';

/// Big weight/rupee numbers.
const TextStyle bigNumberStyle = TextStyle(
  fontFamily: numberFont,
  fontFamilyFallback: [bodyFont],
  fontSize: 48,
  height: 1.05,
  fontWeight: FontWeight.w700,
  color: AppColors.ink,
  fontFeatures: [FontFeature.tabularFigures()],
);

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.deepGreen,
    primary: AppColors.ink,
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
  final body = base.apply(
    fontFamily: bodyFont,
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  );
  TextStyle? title(TextStyle? s) => s?.copyWith(fontFamily: appFont);
  final text = body.copyWith(
    displayLarge: title(body.displayLarge),
    displayMedium: title(body.displayMedium),
    displaySmall: title(body.displaySmall),
    headlineMedium: title(body.headlineMedium),
    headlineSmall: title(body.headlineSmall),
    titleLarge: title(body.titleLarge),
    titleMedium: title(body.titleMedium),
    titleSmall: title(body.titleSmall),
  );
  const border = BorderSide(color: AppColors.ink, width: 2);

  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: bodyFont,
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
        side: border,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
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
        foregroundColor: AppColors.ink,
        minimumSize: const Size(64, 52),
        side: border,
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
        borderSide: border,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        borderSide: border,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        borderSide: const BorderSide(color: AppColors.deepGreen, width: 3),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
      shape: shape,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.ink,
      unselectedLabelColor: AppColors.inkMuted,
      indicatorColor: AppColors.marketYellow,
      labelStyle: text.labelMedium,
    ),
  );
}
