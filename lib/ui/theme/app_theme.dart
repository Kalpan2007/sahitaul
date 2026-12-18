import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_typography.dart';
import 'app_spacing.dart';
import 'app_animations.dart';

/// SahiTaul complete theme — Material 3 with custom Indian market optimizations
/// Light & dark themes with generous touch targets, high contrast, smooth animations

/// Light theme
final ThemeData lightTheme = _buildTheme(lightColorScheme, lightTextTheme);

/// Dark theme
final ThemeData darkTheme = _buildTheme(darkColorScheme, darkTextTheme);

ThemeData _buildTheme(ColorScheme colorScheme, TextTheme textTheme) {
  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    textTheme: textTheme,

    // ============================================
    // SCAFFOLD & APP BAR
    // ============================================
    scaffoldBackgroundColor: colorScheme.surface,
    appBarTheme: AppBarTheme(
      centerTitle: true,
      elevation: AppElevation.level0,
      scrolledUnderElevation: AppElevation.level1,
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      titleTextStyle: textTheme.headlineSmall!.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      toolbarHeight: 56,
      shape: const Border(
        bottom: BorderSide(
          color: Color(0xFFE0E2E5),
          width: 0.5,
        ),
      ),
    ),

    // ============================================
    // BUTTONS — generous touch targets (min 56x56)
    // ============================================
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(AppTouchTarget.comfortable, AppTouchTarget.comfortable),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.buttonPaddingHorizontal,
          vertical: AppSpacing.buttonPaddingVertical,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        elevation: AppElevation.level1,
        shadowColor: colorScheme.shadow.withValues(alpha: 0.15),
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        textStyle: textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ).copyWith(
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return colorScheme.onPrimary.withValues(alpha: 0.1);
          }
          if (states.contains(WidgetState.hovered)) {
            return colorScheme.onPrimary.withValues(alpha: 0.08);
          }
          return null;
        }),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(AppTouchTarget.comfortable, AppTouchTarget.comfortable),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.buttonPaddingHorizontal,
          vertical: AppSpacing.buttonPaddingVertical,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        side: BorderSide(color: colorScheme.outline, width: 1.5),
        backgroundColor: Colors.transparent,
        foregroundColor: colorScheme.primary,
        textStyle: textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ).copyWith(
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return colorScheme.primary.withValues(alpha: 0.1);
          }
          if (states.contains(WidgetState.hovered)) {
            return colorScheme.primary.withValues(alpha: 0.05);
          }
          return null;
        }),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(AppTouchTarget.min, AppTouchTarget.min),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: colorScheme.primary,
        textStyle: textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w500,
          letterSpacing: 0.2,
        ),
      ).copyWith(
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return colorScheme.primary.withValues(alpha: 0.1);
          }
          if (states.contains(WidgetState.hovered)) {
            return colorScheme.primary.withValues(alpha: 0.05);
          }
          return null;
        }),
      ),
    ),

    // Filled button (for primary actions)
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(AppTouchTarget.generous, AppTouchTarget.comfortable),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        textStyle: textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    ),


    // ============================================
    // INPUT FIELDS — optimized for keypad entry
    // ============================================
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: colorScheme.outline, width: 1.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: colorScheme.outline, width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: colorScheme.primary, width: 2.0),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: colorScheme.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: colorScheme.error, width: 2.0),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: colorScheme.outlineVariant, width: 1.0),
      ),
      labelStyle: textTheme.bodyLarge!.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      hintStyle: textTheme.bodyLarge!.copyWith(
        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
      ),
      errorStyle: textTheme.bodySmall!.copyWith(
        color: colorScheme.error,
        fontWeight: FontWeight.w500,
      ),
      floatingLabelStyle: textTheme.bodyMedium!.copyWith(
        color: colorScheme.primary,
        fontWeight: FontWeight.w500,
      ),
      prefixIconColor: colorScheme.onSurfaceVariant,
      suffixIconColor: colorScheme.onSurfaceVariant,
      iconColor: colorScheme.onSurfaceVariant,
      counterStyle: textTheme.bodySmall!.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
    ),

    // ============================================
    // CARDS
    // ============================================
    cardTheme: CardThemeData(
      elevation: AppElevation.level1,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.1),
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          width: 0.5,
        ),
      ),
      margin: const EdgeInsets.all(AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
    ),

    // ============================================
    // DIALOGS & BOTTOM SHEETS
    // ============================================
    dialogTheme: DialogThemeData(
      elevation: AppElevation.level4,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.3),
      backgroundColor: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
      titleTextStyle: textTheme.headlineSmall!.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      contentTextStyle: textTheme.bodyLarge!.copyWith(
        color: colorScheme.onSurface,
      ),
      alignment: Alignment.center,
    ),

    bottomSheetTheme: BottomSheetThemeData(
      elevation: AppElevation.level3,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.2),
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.bottomSheet),
        ),
      ),
      modalBackgroundColor: colorScheme.surface,
      dragHandleColor: colorScheme.onSurfaceVariant,
      showDragHandle: true,
      constraints: const BoxConstraints(minHeight: 100),
    ),

    // ============================================
    // CHIPS
    // ============================================
    chipTheme: ChipThemeData(
      backgroundColor: colorScheme.surfaceContainerHighest,
      disabledColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      selectedColor: colorScheme.primaryContainer,
      secondarySelectedColor: colorScheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.chipPaddingHorizontal,
        vertical: AppSpacing.chipPaddingVertical,
      ),
      labelStyle: textTheme.labelMedium!.copyWith(
        color: colorScheme.onSurface,
      ),
      secondaryLabelStyle: textTheme.labelMedium!.copyWith(
        color: colorScheme.onPrimaryContainer,
      ),
      brightness: colorScheme.brightness,
      elevation: AppElevation.level0,
      pressElevation: AppElevation.level1,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        side: BorderSide(color: colorScheme.outlineVariant, width: 0.5),
      ),
      showCheckmark: true,
      checkmarkColor: colorScheme.primary,
    ),

    // ============================================
    // TABS
    // ============================================
    tabBarTheme: TabBarThemeData(
      labelStyle: textTheme.labelLarge!.copyWith(fontWeight: FontWeight.w600),
      unselectedLabelStyle: textTheme.labelLarge!.copyWith(fontWeight: FontWeight.w400),
      indicatorSize: TabBarIndicatorSize.label,
      indicator: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        color: colorScheme.primaryContainer,
      ),
      dividerColor: colorScheme.outlineVariant,
      labelColor: colorScheme.onPrimaryContainer,
      unselectedLabelColor: colorScheme.onSurfaceVariant,
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return colorScheme.primary.withValues(alpha: 0.1);
        }
        return null;
      }),
    ),

    // ============================================
    // LIST TILES
    // ============================================
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.listItemPadding,
        vertical: AppSpacing.xs,
      ),
      minLeadingWidth: 40,
      minVerticalPadding: AppSpacing.sm,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      tileColor: Colors.transparent,
      selectedTileColor: colorScheme.primaryContainer.withValues(alpha: 0.5),
      iconColor: colorScheme.onSurfaceVariant,
      textColor: colorScheme.onSurface,
      titleTextStyle: textTheme.titleMedium!.copyWith(
        fontWeight: FontWeight.w500,
      ),
      subtitleTextStyle: textTheme.bodyMedium!.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      leadingAndTrailingTextStyle: textTheme.bodyMedium!.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
    ),

    // ============================================
    // DIVIDERS
    // ============================================
    dividerTheme: DividerThemeData(
      color: colorScheme.outlineVariant,
      thickness: 0.5,
      space: AppSpacing.md,
      indent: 0,
      endIndent: 0,
    ),

    // ============================================
    // SNACK BARS
    // ============================================
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colorScheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium!.copyWith(
        color: colorScheme.onInverseSurface,
      ),
      actionTextColor: colorScheme.primary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      elevation: AppElevation.level3,
    ),

    // ============================================
    // FLOATING ACTION BUTTON
    // ============================================
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: AppElevation.level2,
      focusElevation: AppElevation.level3,
      hoverElevation: AppElevation.level3,
      highlightElevation: AppElevation.level4,
      backgroundColor: colorScheme.primary,
      foregroundColor: colorScheme.onPrimary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.fab),
      ),
      extendedPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      extendedTextStyle: textTheme.labelLarge!.copyWith(
        fontWeight: FontWeight.w600,
      ),
    ),

    // ============================================
    // NAVIGATION BAR / RAIL
    // ============================================
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: AppElevation.level3,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.2),
      backgroundColor: colorScheme.surface,
      indicatorColor: colorScheme.primaryContainer,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return textTheme.labelSmall!.copyWith(
            fontWeight: FontWeight.w600,
            color: colorScheme.onPrimaryContainer,
          );
        }
        return textTheme.labelSmall!.copyWith(
          color: colorScheme.onSurfaceVariant,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return IconThemeData(
            color: colorScheme.onPrimaryContainer,
            size: AppIconSize.md,
          );
        }
        return IconThemeData(
          color: colorScheme.onSurfaceVariant,
          size: AppIconSize.md,
        );
      }),
    ),

    // ============================================
    // PROGRESS INDICATORS
    // ============================================
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colorScheme.primary,
      linearTrackColor: colorScheme.surfaceContainerHighest,
      circularTrackColor: colorScheme.surfaceContainerHighest,
      refreshBackgroundColor: colorScheme.surfaceContainerHighest,
    ),

    // ============================================
    // SLIDER
    // ============================================
    sliderTheme: SliderThemeData(
      activeTrackColor: colorScheme.primary,
      inactiveTrackColor: colorScheme.surfaceContainerHighest,
      thumbColor: colorScheme.primary,
      overlayColor: colorScheme.primary.withValues(alpha: 0.1),
      valueIndicatorColor: colorScheme.primary,
      valueIndicatorTextStyle: textTheme.labelSmall!.copyWith(
        color: colorScheme.onPrimary,
      ),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
    ),

    // ============================================
    // SWITCH
    // ============================================
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return colorScheme.primary;
        }
        return colorScheme.outline;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return colorScheme.primary.withValues(alpha: 0.5);
        }
        return colorScheme.surfaceContainerHighest;
      }),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return colorScheme.primary.withValues(alpha: 0.1);
        }
        return null;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return colorScheme.primary;
        }
        return colorScheme.outline;
      }),
    ),

    // ============================================
    // CHECKBOX / RADIO
    // ============================================
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return colorScheme.primary;
        }
        return Colors.transparent;
      }),
      checkColor: WidgetStateProperty.all(colorScheme.onPrimary),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return colorScheme.primary.withValues(alpha: 0.1);
        }
        return null;
      }),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      side: BorderSide(color: colorScheme.outline, width: 2),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.comfortable,
    ),

    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return colorScheme.primary;
        }
        return colorScheme.onSurfaceVariant;
      }),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return colorScheme.primary.withValues(alpha: 0.1);
        }
        return null;
      }),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.comfortable,
    ),

    // ============================================
    // TOOLTIPS
    // ============================================
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: colorScheme.inverseSurface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      textStyle: textTheme.labelSmall!.copyWith(
        color: colorScheme.onInverseSurface,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      verticalOffset: 8,
      preferBelow: true,
      excludeFromSemantics: false,
    ),

    // ============================================
    // SELECTION / TEXT SELECTION
    // ============================================
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colorScheme.primary,
      selectionColor: colorScheme.primaryContainer,
      selectionHandleColor: colorScheme.primary,
    ),

    // ============================================
    // SCROLLBAR
    // ============================================
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.all(colorScheme.outline),
      trackColor: WidgetStateProperty.all(colorScheme.surfaceContainerHighest),
      thickness: WidgetStateProperty.all(6),
      radius: const Radius.circular(AppRadius.full),
      crossAxisMargin: 4,
      mainAxisMargin: 4,
      minThumbLength: 48,
    ),

    // ============================================
    // DATE / TIME PICKERS
    // ============================================
    datePickerTheme: DatePickerThemeData(
      backgroundColor: colorScheme.surface,
      surfaceTintColor: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
      headerBackgroundColor: colorScheme.primaryContainer,
      headerForegroundColor: colorScheme.onPrimaryContainer,
      dayStyle: textTheme.bodyMedium!.copyWith(
        color: colorScheme.onSurface,
      ),
      weekdayStyle: textTheme.labelMedium!.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      yearStyle: textTheme.titleMedium!.copyWith(
        color: colorScheme.onSurface,
      ),
      todayBackgroundColor: WidgetStateProperty.all(colorScheme.primaryContainer),
      todayForegroundColor: WidgetStateProperty.all(colorScheme.onPrimaryContainer),
      rangePickerBackgroundColor: colorScheme.surface,
      rangePickerHeaderBackgroundColor: colorScheme.primaryContainer,
      rangePickerHeaderForegroundColor: colorScheme.onPrimaryContainer,
    ),

    timePickerTheme: TimePickerThemeData(
      backgroundColor: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
      hourMinuteShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      hourMinuteColor: colorScheme.surfaceContainerHighest,
      dayPeriodColor: colorScheme.surfaceContainerHighest,
      hourMinuteTextStyle: textTheme.titleLarge!.copyWith(
        color: colorScheme.onSurface,
      ),
      dayPeriodTextStyle: textTheme.labelLarge!.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      dialHandColor: colorScheme.primary,
      dialBackgroundColor: colorScheme.surfaceContainerHighest,
      entryModeIconColor: colorScheme.onSurfaceVariant,
    ),

    // ============================================
    // EXTENSIONS — custom theme extensions
    // ============================================
    extensions: <ThemeExtension<dynamic>>[
      _SahiTaulThemeExtension(
        spacing: const AppSpacing(),
        radius: const AppRadius(),
        touchTarget: const AppTouchTarget(),
        iconSize: const AppIconSize(),
        elevation: const AppElevation(),
        duration: const AppDuration(),
        curve: const AppCurve(),
      ),
    ],
  );
}

/// Custom theme extension for easy access to spacing, radius, etc.
class _SahiTaulThemeExtension extends ThemeExtension<_SahiTaulThemeExtension> {
  final AppSpacing spacing;
  final AppRadius radius;
  final AppTouchTarget touchTarget;
  final AppIconSize iconSize;
  final AppElevation elevation;
  final AppDuration duration;
  final AppCurve curve;

  const _SahiTaulThemeExtension({
    required this.spacing,
    required this.radius,
    required this.touchTarget,
    required this.iconSize,
    required this.elevation,
    required this.duration,
    required this.curve,
  });

  @override
  _SahiTaulThemeExtension copyWith({
    AppSpacing? spacing,
    AppRadius? radius,
    AppTouchTarget? touchTarget,
    AppIconSize? iconSize,
    AppElevation? elevation,
    AppDuration? duration,
    AppCurve? curve,
  }) {
    return _SahiTaulThemeExtension(
      spacing: spacing ?? this.spacing,
      radius: radius ?? this.radius,
      touchTarget: touchTarget ?? this.touchTarget,
      iconSize: iconSize ?? this.iconSize,
      elevation: elevation ?? this.elevation,
      duration: duration ?? this.duration,
      curve: curve ?? this.curve,
    );
  }

  @override
  _SahiTaulThemeExtension lerp(ThemeExtension<_SahiTaulThemeExtension>? other, double t) {
    if (other is! _SahiTaulThemeExtension) return this;
    return this; // Discrete values, no interpolation
  }
}

/// Extension for easy access to custom theme values
extension SahiTaulTheme on BuildContext {
  _SahiTaulThemeExtension get sahiTaul => Theme.of(this).extension<_SahiTaulThemeExtension>()!;

  AppSpacing get spacing => sahiTaul.spacing;
  AppRadius get radius => sahiTaul.radius;
  AppTouchTarget get touchTarget => sahiTaul.touchTarget;
  AppIconSize get iconSize => sahiTaul.iconSize;
  AppElevation get elevation => sahiTaul.elevation;
  AppDuration get duration => sahiTaul.duration;
  AppCurve get curve => sahiTaul.curve;
}