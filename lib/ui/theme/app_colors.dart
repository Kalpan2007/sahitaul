import 'package:flutter/material.dart';
import '../widgets/scale_status_banner.dart';

/// SahiTaul color system — high contrast, sunlight-readable, Indian market optimized
/// Light & dark schemes with semantic scale-check colors (OK / Check Again / Scale Wrong)

/// Semantic status colors (used across the app for scale check results)
class StatusColors {
  StatusColors._();

  // OK Green — scale reads within tolerance
  static const Color okGreen = Color(0xFF16A34A);
  static const Color okGreenLight = Color(0xFF22C55E);
  static const Color okGreenDark = Color(0xFF15803D);

  // Check Again Amber — borderline / needs re-check
  static const Color checkAgainAmber = Color(0xFFD97706);
  static const Color checkAgainAmberLight = Color(0xFFF59E0B);
  static const Color checkAgainAmberDark = Color(0xFFB45309);

  // Scale Wrong Red — scale is cheating / outside tolerance
  static const Color scaleWrongRed = Color(0xFFDC2626);
  static const Color scaleWrongRedLight = Color(0xFFEF4444);
  static const Color scaleWrongRedDark = Color(0xFFB91C1C);

  // Container/background variants for banners
  static const Color okGreenContainer = Color(0xFFD1FAE5); // green-100
  static const Color okGreenContainerDark = Color(0xFF064E3B); // green-900

  static const Color checkAgainAmberContainer = Color(0xFFFEF3C7); // amber-100
  static const Color checkAgainAmberContainerDark = Color(0xFF78350F); // amber-900

  static const Color scaleWrongRedContainer = Color(0xFFFEE2E2); // red-100
  static const Color scaleWrongRedContainerDark = Color(0xFF7F1D1D); // red-900

  /// Gets the status color for a given UI ScaleStatus
  static Color getStatusColor(ScaleStatus uiStatus) {
    switch (uiStatus) {
      case ScaleStatus.ok:
        return okGreen;
      case ScaleStatus.checkAgain:
        return checkAgainAmber;
      case ScaleStatus.scaleWrong:
        return scaleWrongRed;
    }
  }
}

/// Light color scheme — optimized for outdoor sunlight readability
/// High contrast ratios (WCAG AA/AAA) against white/light backgrounds
const ColorScheme lightColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF1E3A5F),        // Deep navy — brand primary
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFD6E4F0),
  onPrimaryContainer: Color(0xFF001D3A),

  secondary: Color(0xFF006874),      // Teal — secondary actions
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFCFE8EB),
  onSecondaryContainer: Color(0xFF002026),

  tertiary: Color(0xFF7C2D00),       // Burnt orange — accent/tertiary
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFFFDBCB),
  onTertiaryContainer: Color(0xFF380D00),

  error: StatusColors.scaleWrongRed,
  onError: Color(0xFFFFFFFF),
  errorContainer: StatusColors.scaleWrongRedContainer,
  onErrorContainer: StatusColors.scaleWrongRedDark,

  surface: Color(0xFFFCFCFC),
  onSurface: Color(0xFF1A1C1E),
  surfaceContainerHighest: Color(0xFFE0E2E5),
  onSurfaceVariant: Color(0xFF44474A),

  outline: Color(0xFF74777A),
  outlineVariant: Color(0xFFC4C6C9),

  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  inverseSurface: Color(0xFF2F3033),
  onInverseSurface: Color(0xFFF1F0F4),
  inversePrimary: Color(0xFFA8C8E8),

  surfaceTint: Color(0xFF1E3A5F),
);

/// Dark color scheme — true dark (not grey), high contrast for night markets
const ColorScheme darkColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFA8C8E8),        // Light navy tint
  onPrimary: Color(0xFF001D3A),
  primaryContainer: Color(0xFF003358),
  onPrimaryContainer: Color(0xFFD6E4F0),

  secondary: Color(0xFF81D5E3),      // Light teal
  onSecondary: Color(0xFF002026),
  secondaryContainer: Color(0xFF00383E),
  onSecondaryContainer: Color(0xFFCFE8EB),

  tertiary: Color(0xFFFFB590),       // Light burnt orange
  onTertiary: Color(0xFF380D00),
  tertiaryContainer: Color(0xFF5A1800),
  onTertiaryContainer: Color(0xFFFFDBCB),

  error: StatusColors.scaleWrongRedLight,
  onError: Color(0xFF000000),
  errorContainer: StatusColors.scaleWrongRedContainerDark,
  onErrorContainer: StatusColors.scaleWrongRedLight,

  surface: Color(0xFF1A1C1E),
  onSurface: Color(0xFFE4E2E6),
  surfaceContainerHighest: Color(0xFF44474A),
  onSurfaceVariant: Color(0xFFC4C6C9),

  outline: Color(0xFF8E9093),
  outlineVariant: Color(0xFF44474A),

  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  inverseSurface: Color(0xFFE4E2E6),
  onInverseSurface: Color(0xFF2F3033),
  inversePrimary: Color(0xFF1E3A5F),

  surfaceTint: Color(0xFFA8C8E8),
);

/// Extension for easy access to status colors from ColorScheme
extension StatusColorsExtension on ColorScheme {
  Color get okGreen => StatusColors.okGreen;
  Color get okGreenLight => StatusColors.okGreenLight;
  Color get okGreenDark => StatusColors.okGreenDark;
  Color get okGreenContainer => StatusColors.okGreenContainer;
  Color get okGreenContainerDark => StatusColors.okGreenContainerDark;

  Color get checkAgainAmber => StatusColors.checkAgainAmber;
  Color get checkAgainAmberLight => StatusColors.checkAgainAmberLight;
  Color get checkAgainAmberDark => StatusColors.checkAgainAmberDark;
  Color get checkAgainAmberContainer => StatusColors.checkAgainAmberContainer;
  Color get checkAgainAmberContainerDark => StatusColors.checkAgainAmberContainerDark;

  Color get scaleWrongRed => StatusColors.scaleWrongRed;
  Color get scaleWrongRedLight => StatusColors.scaleWrongRedLight;
  Color get scaleWrongRedDark => StatusColors.scaleWrongRedDark;
  Color get scaleWrongRedContainer => StatusColors.scaleWrongRedContainer;
  Color get scaleWrongRedContainerDark => StatusColors.scaleWrongRedContainerDark;
}