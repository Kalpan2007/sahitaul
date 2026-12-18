import 'package:flutter/material.dart';

/// SahiTaul typography system
/// Inter for Latin + Noto Sans Devanagari for Hindi
/// Slightly larger base sizes for Indian market readability (outdoor, varying literacy)

/// Font family names (must be added to pubspec.yaml fonts section)
class AppFontFamily {
  AppFontFamily._();

  static const String inter = 'Inter';
  static const String notoSansDevanagari = 'NotoSansDevanagari';
}

/// TextTheme for light theme — using Inter + Noto Sans Devanagari
TextTheme lightTextTheme = _createTextTheme(Brightness.light);

/// TextTheme for dark theme — using Inter + Noto Sans Devanagari
TextTheme darkTextTheme = _createTextTheme(Brightness.dark);

/// Base font sizes — scaled up ~10% for Indian market readability
/// These work well for outdoor usage at vegetable stalls
const double _baseFontSize = 15.0; // Material default is 14
const double _scaleFactor = 1.05; // Slightly larger for Indian market

TextTheme _createTextTheme(Brightness brightness) {
  final Color onSurface = brightness == Brightness.light
      ? const Color(0xFF1A1C1E)
      : const Color(0xFFE4E2E6);
  final Color onSurfaceVariant = brightness == Brightness.light
      ? const Color(0xFF44474A)
      : const Color(0xFFC4C6C9);

  return TextTheme(
    // Display styles — large headers, hero text
    displayLarge: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 57 * _scaleFactor,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.25,
      height: 1.12,
      color: onSurface,
    ),
    displayMedium: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 45 * _scaleFactor,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
      height: 1.16,
      color: onSurface,
    ),
    displaySmall: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 36 * _scaleFactor,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
      height: 1.22,
      color: onSurface,
    ),

    // Headline styles — section headers
    headlineLarge: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 32 * _scaleFactor,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      height: 1.25,
      color: onSurface,
    ),
    headlineMedium: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 28 * _scaleFactor,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      height: 1.29,
      color: onSurface,
    ),
    headlineSmall: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 24 * _scaleFactor,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      height: 1.33,
      color: onSurface,
    ),

    // Title styles — card titles, list items
    titleLarge: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 22 * _scaleFactor,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
      height: 1.27,
      color: onSurface,
    ),
    titleMedium: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 16 * _scaleFactor,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.15,
      height: 1.50,
      color: onSurface,
    ),
    titleSmall: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 14 * _scaleFactor,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.1,
      height: 1.43,
      color: onSurfaceVariant,
    ),

    // Body styles — main reading text
    bodyLarge: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 16 * _scaleFactor,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.5,
      height: 1.50,
      color: onSurface,
    ),
    bodyMedium: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 14 * _scaleFactor,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.25,
      height: 1.43,
      color: onSurface,
    ),
    bodySmall: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 12 * _scaleFactor,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.4,
      height: 1.33,
      color: onSurfaceVariant,
    ),

    // Label styles — buttons, chips, captions
    labelLarge: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 14 * _scaleFactor,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.1,
      height: 1.43,
      color: onSurface,
    ),
    labelMedium: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 12 * _scaleFactor,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
      height: 1.33,
      color: onSurfaceVariant,
    ),
    labelSmall: TextStyle(
      fontFamily: AppFontFamily.inter,
      fontSize: 11 * _scaleFactor,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
      height: 1.45,
      color: onSurfaceVariant,
    ),
  );
}

/// Hindi/Devanagari text theme variant
/// Use this for Hindi text by merging with the base theme
TextTheme hindiTextTheme = TextTheme(
  displayLarge: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 57 * _scaleFactor,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.25,
    height: 1.3, // Slightly taller for Devanagari
  ),
  displayMedium: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 45 * _scaleFactor,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.3,
  ),
  displaySmall: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 36 * _scaleFactor,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.3,
  ),
  headlineLarge: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 32 * _scaleFactor,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.3,
  ),
  headlineMedium: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 28 * _scaleFactor,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.3,
  ),
  headlineSmall: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 24 * _scaleFactor,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.3,
  ),
  titleLarge: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 22 * _scaleFactor,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    height: 1.3,
  ),
  titleMedium: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 16 * _scaleFactor,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.15,
    height: 1.5,
  ),
  titleSmall: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 14 * _scaleFactor,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    height: 1.43,
  ),
  bodyLarge: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 16 * _scaleFactor,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.5,
    height: 1.5,
  ),
  bodyMedium: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 14 * _scaleFactor,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.25,
    height: 1.43,
  ),
  bodySmall: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 12 * _scaleFactor,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.4,
    height: 1.33,
  ),
  labelLarge: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 14 * _scaleFactor,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    height: 1.43,
  ),
  labelMedium: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 12 * _scaleFactor,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
    height: 1.33,
  ),
  labelSmall: TextStyle(
    fontFamily: AppFontFamily.notoSansDevanagari,
    fontSize: 11 * _scaleFactor,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
    height: 1.45,
  ),
);

/// Helper extension to apply Hindi font to any text style
extension HindiTextStyle on TextStyle {
  TextStyle get hindi => copyWith(
        fontFamily: AppFontFamily.notoSansDevanagari,
        height: (height ?? 1.0) * 1.1, // Devanagari needs more line height
      );

  TextStyle get hindiBold => hindi.copyWith(fontWeight: FontWeight.w700);
  TextStyle get hindiMedium => hindi.copyWith(fontWeight: FontWeight.w500);
  TextStyle get hindiRegular => hindi.copyWith(fontWeight: FontWeight.w400);
}

/// Semantic text styles for the scale check flow
class ScaleCheckTextStyles {
  ScaleCheckTextStyles._();

  /// Step labels: A, G, T
  static TextStyle stepLabel(BuildContext context) => Theme.of(context)
      .textTheme
      .headlineMedium!
      .copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5);

  /// Step descriptions
  static TextStyle stepDescription(BuildContext context) => Theme.of(context)
      .textTheme
      .bodyLarge!
      .copyWith(fontWeight: FontWeight.w400, height: 1.6);

  /// Weight display (large numbers on result screen)
  static TextStyle weightDisplay(BuildContext context) => Theme.of(context)
      .textTheme
      .displayLarge!
      .copyWith(fontWeight: FontWeight.w700, letterSpacing: -1.0, height: 1.0);

  /// Weight unit (g, kg)
  static TextStyle weightUnit(BuildContext context) => Theme.of(context)
      .textTheme
      .headlineMedium!
      .copyWith(fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurfaceVariant);

  /// Status text (OK / Check Again / Scale Wrong)
  static TextStyle statusText(BuildContext context) => Theme.of(context)
      .textTheme
      .headlineSmall!
      .copyWith(fontWeight: FontWeight.w600);

  /// Bill amount display
  static TextStyle billAmount(BuildContext context) => Theme.of(context)
      .textTheme
      .displayMedium!
      .copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.5);

  /// Rate per kg display
  static TextStyle ratePerKg(BuildContext context) => Theme.of(context)
      .textTheme
      .titleLarge!
      .copyWith(fontWeight: FontWeight.w500);
}