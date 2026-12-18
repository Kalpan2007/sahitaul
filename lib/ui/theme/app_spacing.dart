import 'package:flutter/material.dart';

/// SahiTaul spacing & sizing system
/// Consistent scale for spacing, border radius, touch targets, and icon sizes
/// Optimized for one-handed use at crowded vegetable stalls

/// Spacing scale (in logical pixels)
/// Base unit = 4dp, following Material 3 4dp grid
class AppSpacing {
  const AppSpacing();

  // Base spacing units
  static const double xs = 4.0;   // 1 unit
  static const double sm = 8.0;   // 2 units
  static const double md = 16.0;  // 4 units - default
  static const double lg = 24.0;  // 6 units
  static const double xl = 32.0;  // 8 units
  static const double xxl = 48.0; // 12 units
  static const double xxxl = 64.0; // 16 units

  // Semantic spacing aliases
  static const double screenPadding = md;      // 16 - screen edges
  static const double cardPadding = md;        // 16 - inside cards
  static const double sectionGap = lg;         // 24 - between sections
  static const double componentGap = md;       // 16 - between components
  static const double elementGap = sm;         // 8 - between related elements
  static const double inlineGap = xs;          // 4 - inline elements
  static const double buttonPaddingHorizontal = lg; // 24 - button horizontal
  static const double buttonPaddingVertical = md;   // 16 - button vertical
  static const double fabMargin = md;          // 16 - FAB from edge
  static const double bottomSheetPadding = lg; // 24 - bottom sheet content
  static const double dialogPadding = lg;      // 24 - dialog content
  static const double listItemPadding = md;    // 16 - list tile padding
  static const double chipPaddingHorizontal = sm; // 8 - chip horizontal
  static const double chipPaddingVertical = xs;   // 4 - chip vertical
}

/// Border radius scale
class AppRadius {
  const AppRadius();

  static const double none = 0.0;
  static const double xs = 4.0;   // Small elements, chips
  static const double sm = 8.0;   // Buttons, inputs, cards (default)
  static const double md = 12.0;  // Medium cards, dialogs
  static const double lg = 16.0;  // Large cards, bottom sheets
  static const double xl = 24.0;  // Full-screen modals, hero sections
  static const double full = 9999.0; // Pills, circles

  // Semantic aliases
  static const double button = sm;      // 8 - buttons
  static const double input = sm;       // 8 - text fields
  static const double card = md;        // 12 - cards
  static const double dialog = lg;      // 16 - dialogs
  static const double bottomSheet = xl; // 24 - bottom sheets
  static const double chip = full;      // Full - chips
  static const double fab = full;       // Full - FAB
  static const double avatar = full;    // Full - avatars
}

/// Touch target sizes
/// Minimum 48x48dp for accessibility (Material 3), but we use 56x56 for outdoor/stall use
class AppTouchTarget {
  const AppTouchTarget();

  static const double min = 48.0;      // Material 3 minimum
  static const double comfortable = 56.0; // Our default for outdoor use
  static const double generous = 64.0;   // For primary actions
  static const double keypadKey = 60.0;  // Numeric keypad keys

  // Icon sizes within touch targets
  static const double iconSmall = 20.0;   // Inside 48dp target
  static const double iconMedium = 24.0;  // Inside 56dp target
  static const double iconLarge = 28.0;   // Inside 64dp target
  static const double iconXLarge = 32.0;  // Standalone feature icons
}

/// Icon sizes
class AppIconSize {
  const AppIconSize();

  static const double xs = 16.0;
  static const double sm = 20.0;
  static const double md = 24.0;  // Default
  static const double lg = 28.0;
  static const double xl = 32.0;
  static const double xxl = 48.0; // Feature/hero icons
}

/// Elevation scale (Material 3 uses surface tint + shadow)
class AppElevation {
  const AppElevation();

  static const double level0 = 0.0;
  static const double level1 = 1.0;  // Cards, chips
  static const double level2 = 3.0;  // Raised buttons, FAB rest
  static const double level3 = 6.0;  // FAB pressed, bottom sheets
  static const double level4 = 8.0;  // Dialogs, modals
  static const double level5 = 12.0; // Nav drawers, max elevation
}

/// Layout breakpoints (for responsive design)
class AppBreakpoint {
  AppBreakpoint._();

  static const double mobile = 600.0;   // < 600: mobile
  static const double tablet = 900.0;   // 600-900: tablet
  static const double desktop = 1200.0; // 900-1200: desktop
  static const double wide = 1800.0;    // > 1200: wide desktop

  static bool isMobile(double width) => width < mobile;
  static bool isTablet(double width) => width >= mobile && width < desktop;
  static bool isDesktop(double width) => width >= desktop;
}

/// Safe area helpers for notches, system bars
class AppSafeArea {
  AppSafeArea._();

  static EdgeInsets get screen => EdgeInsets.only(
        top: MediaQueryData.fromWindow(WidgetsBinding.instance.window).padding.top,
        bottom: MediaQueryData.fromWindow(WidgetsBinding.instance.window).padding.bottom,
        left: MediaQueryData.fromWindow(WidgetsBinding.instance.window).padding.left,
        right: MediaQueryData.fromWindow(WidgetsBinding.instance.window).padding.right,
      );

  static EdgeInsets get horizontal => EdgeInsets.symmetric(
        horizontal: MediaQueryData.fromWindow(WidgetsBinding.instance.window).padding.left > 0
            ? MediaQueryData.fromWindow(WidgetsBinding.instance.window).padding.left
            : AppSpacing.screenPadding,
      );

  // Extension method for easy access in build context
  static EdgeInsets of(BuildContext context) => MediaQuery.of(context).padding;
}


/// Extension for convenient spacing access in build methods
extension SpacingExtensions on BuildContext {
  double get spacingXs => AppSpacing.xs;
  double get spacingSm => AppSpacing.sm;
  double get spacingMd => AppSpacing.md;
  double get spacingLg => AppSpacing.lg;
  double get spacingXl => AppSpacing.xl;
  double get spacingXxl => AppSpacing.xxl;

  double get radiusXs => AppRadius.xs;
  double get radiusSm => AppRadius.sm;
  double get radiusMd => AppRadius.md;
  double get radiusLg => AppRadius.lg;
  double get radiusXl => AppRadius.xl;
  double get radiusFull => AppRadius.full;

  double get touchMin => AppTouchTarget.min;
  double get touchComfortable => AppTouchTarget.comfortable;
  double get touchGenerous => AppTouchTarget.generous;

  double get iconSm => AppIconSize.sm;
  double get iconMd => AppIconSize.md;
  double get iconLg => AppIconSize.lg;
}