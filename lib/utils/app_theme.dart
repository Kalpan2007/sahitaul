// lib/utils/app_theme.dart
// DEPRECATED: Use lib/ui/theme/app_theme.dart instead.
// This file is kept for backward compatibility during migration.
// DO NOT ADD NEW CODE HERE — migrate to lib/ui/theme/app_theme.dart.

import 'package:flutter/material.dart';
import '../ui/theme/app_theme.dart' as new_theme;
import '../core/scale_math.dart' show ScaleStatus;

/// @deprecated Use new_theme.lightTheme from lib/ui/theme/app_theme.dart
@Deprecated('Use new_theme.lightTheme from lib/ui/theme/app_theme.dart')
ThemeData get lightTheme => new_theme.lightTheme;

/// @deprecated Use new_theme.darkTheme from lib/ui/theme/app_theme.dart
@Deprecated('Use new_theme.darkTheme from lib/ui/theme/app_theme.dart')
ThemeData get darkTheme => new_theme.darkTheme;

/// @deprecated Use AppThemeExtension from lib/ui/theme/app_theme.dart
@Deprecated('Use Theme.of(context).extension<AppThemeExtension>()')
class AppTheme {
  // Color palette (deprecated — use AppThemeExtension.colors)
  static const Color primaryGreen = Color(0xFF2E7D32);
  static const Color primaryGreenLight = Color(0xFF4CAF50);
  static const Color primaryGreenDark = Color(0xFF1B5E20);

  static const Color warningAmber = Color(0xFFF57F17);
  static const Color warningAmberLight = Color(0xFFFFB300);
  static const Color warningAmberDark = Color(0xFFE65100);

  static const Color dangerRed = Color(0xFFC62828);
  static const Color dangerRedLight = Color(0xFFEF5350);
  static const Color dangerRedDark = Color(0xFFB71C1C);

  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceGrey = Color(0xFFF5F5F5);
  static const Color surfaceDark = Color(0xFF121212);

  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnSurface = Color(0xFF212121);

  static const Color borderColor = Color(0xFFE0E0E0);
  static const Color dividerColor = Color(0xFFBDBDBD);

  // Spacing (deprecated — use AppSpacing from lib/ui/theme/app_spacing.dart)
  static const double spacingXS = 4.0;
  static const double spacingS = 8.0;
  static const double spacingM = 16.0;
  static const double spacingL = 24.0;
  static const double spacingXL = 32.0;
  static const double spacingXXL = 48.0;

  // Border radius (deprecated — use AppRadius from lib/ui/theme/app_spacing.dart)
  static const double radiusS = 8.0;
  static const double radiusM = 12.0;
  static const double radiusL = 16.0;
  static const double radiusXL = 24.0;
  static const double radiusFull = 999.0;

  // Typography (deprecated — use AppTextStyles from lib/ui/theme/app_typography.dart)
  static const TextStyle headlineLarge = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: textPrimary,
    letterSpacing: -0.5,
  );

  static const TextStyle headlineMedium = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: textPrimary,
    letterSpacing: -0.3,
  );

  static const TextStyle headlineSmall = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: textPrimary,
    letterSpacing: -0.2,
  );

  static const TextStyle titleLarge = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );

  static const TextStyle titleMedium = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );

  static const TextStyle titleSmall = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: textPrimary,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: textPrimary,
    height: 1.5,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: textSecondary,
    height: 1.4,
  );

  static const TextStyle labelLarge = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: textPrimary,
  );

  static const TextStyle labelMedium = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: textPrimary,
  );

  static const TextStyle labelSmall = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: textSecondary,
  );

  static const TextStyle monospaceLarge = TextStyle(
    fontSize: 48,
    fontWeight: FontWeight.w700,
    color: textPrimary,
    fontFamily: 'monospace',
    letterSpacing: -1.0,
  );

  static const TextStyle monospaceMedium = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w600,
    color: textPrimary,
    fontFamily: 'monospace',
    letterSpacing: -0.5,
  );

  static const TextStyle monospaceSmall = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: textPrimary,
    fontFamily: 'monospace',
  );

  // Status colors (deprecated — use AppThemeExtension.statusColors)
  static Color getStatusColor(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.green:
        return primaryGreen;
      case ScaleStatus.yellow:
        return warningAmber;
      case ScaleStatus.red:
        return dangerRed;
    }
    // Should not reach here, but required for exhaustiveness
    return dangerRed;
  }

  static Color getStatusColorLight(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.green:
        return primaryGreenLight;
      case ScaleStatus.yellow:
        return warningAmberLight;
      case ScaleStatus.red:
        return dangerRedLight;
    }
    return dangerRedLight;
  }

  static Color getStatusColorDark(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.green:
        return primaryGreenDark;
      case ScaleStatus.yellow:
        return warningAmberDark;
      case ScaleStatus.red:
        return dangerRedDark;
    }
    return dangerRedDark;
  }

  /// Elevated shadow for cards/modals that need depth (deprecated — use AppElevation from lib/ui/theme/app_spacing.dart)
  static List<BoxShadow> get elevatedShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.15),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];
}
