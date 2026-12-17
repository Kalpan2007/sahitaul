import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_animations.dart';
import '../../core/scale_math.dart' as core_math;

/// Scale status banner for ResultScreen
/// Color-coded: Green (OK), Yellow (Check Again), Red (Scale Wrong)
/// Animated color transitions with icons

/// Scale check result status (UI-facing, with descriptive labels)
enum ScaleStatus {
  ok('OK', 'Scale is accurate', StatusColors.okGreen),
  checkAgain('Check Again', 'Borderline reading — re-check recommended', StatusColors.checkAgainAmber),
  scaleWrong('Scale Wrong', 'Scale reading outside tolerance', StatusColors.scaleWrongRed);

  const ScaleStatus(this.label, this.description, this.color);
  final String label;
  final String description;
  final Color color;
}

/// Maps core ScaleStatus to UI ScaleStatus
/// - green → ok (accurate scale)
/// - yellow → checkAgain (borderline, needs recheck)
/// - red → scaleWrong (incorrect reading)
ScaleStatus mapToUiStatus(core_math.ScaleStatus coreStatus) {
  switch (coreStatus) {
    case core_math.ScaleStatus.green:
      return ScaleStatus.ok;
    case core_math.ScaleStatus.yellow:
      return ScaleStatus.checkAgain;
    case core_math.ScaleStatus.red:
      return ScaleStatus.scaleWrong;
  }
  // Exhaustive switch, but analyzer requires explicit return
  throw StateError('Unknown ScaleStatus: $coreStatus');
}

/// Animated status banner widget
class ScaleStatusBanner extends StatefulWidget {
  final ScaleStatus status;
  final String? weightDisplay;
  final String? toleranceDisplay;
  final bool confirmedTwice;
  final VoidCallback? onRecheck;
  final VoidCallback? onDetails;
  final Duration animationDuration;
  final Curve animationCurve;
  final bool showIcon;
  final bool compact;

  const ScaleStatusBanner({
    super.key,
    required this.status,
    this.weightDisplay,
    this.toleranceDisplay,
    this.confirmedTwice = false,
    this.onRecheck,
    this.onDetails,
    this.animationDuration = AppDuration.normal,
    this.animationCurve = AppCurve.standard,
    this.showIcon = true,
    this.compact = false,
  });

  @override
  State<ScaleStatusBanner> createState() => _ScaleStatusBannerState();
}

class _ScaleStatusBannerState extends State<ScaleStatusBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Color?> _backgroundColor;
  late Animation<Color?> _foregroundColor;
  late Animation<double> _scale;
  late Animation<double> _iconRotation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.animationDuration,
      vsync: this,
    );

    _backgroundColor = ColorTween(
      begin: _getContainerColor(widget.status),
      end: widget.status.color,
    ).animate(CurvedAnimation(parent: _controller, curve: widget.animationCurve));

    _foregroundColor = ColorTween(
      begin: _getOnColor(widget.status),
      end: Colors.white,
    ).animate(CurvedAnimation(parent: _controller, curve: widget.animationCurve));

    _scale = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: AppCurve.springGentle),
    );

    _iconRotation = Tween<double>(begin: -0.1, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: AppCurve.springGentle),
    );

    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant ScaleStatusBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _getContainerColor(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.ok:
        return StatusColors.okGreenContainer;
      case ScaleStatus.checkAgain:
        return StatusColors.checkAgainAmberContainer;
      case ScaleStatus.scaleWrong:
        return StatusColors.scaleWrongRedContainer;
    }
  }

  Color _getOnColor(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.ok:
        return StatusColors.okGreenDark;
      case ScaleStatus.checkAgain:
        return StatusColors.checkAgainAmberDark;
      case ScaleStatus.scaleWrong:
        return StatusColors.scaleWrongRedDark;
    }
  }

  IconData _getIcon(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.ok:
        return Icons.check_circle_rounded;
      case ScaleStatus.checkAgain:
        return Icons.warning_amber_rounded;
      case ScaleStatus.scaleWrong:
        return Icons.error_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.scale(
        scale: _scale.value,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(widget.compact ? AppSpacing.md : AppSpacing.lg),
          decoration: BoxDecoration(
            color: _backgroundColor.value,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: widget.status.color.withValues(alpha: 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.status.color.withValues(alpha: 0.15),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: widget.compact ? _buildCompactLayout(theme, isDark) : _buildFullLayout(theme, isDark),
        ),
      ),
    );
  }

  Widget _buildCompactLayout(ThemeData theme, bool isDark) {
    return Row(
      children: [
        if (widget.showIcon) ...[
          Transform.rotate(
            angle: _iconRotation.value,
            child: Icon(
              _getIcon(widget.status),
              size: 24,
              color: _foregroundColor.value,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.status.label,
                style: theme.textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: _foregroundColor.value,
                ),
              ),
              if (widget.weightDisplay != null) ...[
                const SizedBox(height: 2),
                Text(
                  widget.weightDisplay!,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: _foregroundColor.value!.withValues(alpha: 0.9),
                    fontFamily: 'Inter',
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.onRecheck != null)
          TextButton.icon(
            onPressed: widget.onRecheck,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Re-check'),
            style: TextButton.styleFrom(
              foregroundColor: _foregroundColor.value,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFullLayout(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header row with icon and status label
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.showIcon) ...[
              Transform.rotate(
                angle: _iconRotation.value,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: _foregroundColor.value!.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _getIcon(widget.status),
                    size: 28,
                    color: _foregroundColor.value,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.status.label,
                    style: theme.textTheme.headlineSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: _foregroundColor.value,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    widget.status.description,
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: _foregroundColor.value!.withValues(alpha: 0.9),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // Weight and tolerance display
        if (widget.weightDisplay != null || widget.toleranceDisplay != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: _foregroundColor.value!.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                if (widget.weightDisplay != null) ...[
                  Expanded(
                    child: _buildInfoItem(
                      theme,
                      'Measured Weight',
                      widget.weightDisplay!,
                      Icons.monitor_weight_rounded,
                    ),
                  ),
                ],
                if (widget.weightDisplay != null && widget.toleranceDisplay != null)
                  Container(
                    width: 1,
                    height: 40,
                    color: _foregroundColor.value!.withValues(alpha: 0.2),
                    margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  ),
                if (widget.toleranceDisplay != null) ...[
                  Expanded(
                    child: _buildInfoItem(
                      theme,
                      'Tolerance',
                      widget.toleranceDisplay!,
                      Icons.straighten_rounded,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        // Weight and tolerance display
        if (widget.weightDisplay != null || widget.toleranceDisplay != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: _foregroundColor.value!.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                if (widget.weightDisplay != null) ...[
                  Expanded(
                    child: _buildInfoItem(
                      theme,
                      'Measured Weight',
                      widget.weightDisplay!,
                      Icons.monitor_weight_rounded,
                    ),
                  ),
                ],
                if (widget.weightDisplay != null && widget.toleranceDisplay != null)
                  Container(
                    width: 1,
                    height: 40,
                    color: _foregroundColor.value!.withValues(alpha: 0.2),
                    margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  ),
                if (widget.toleranceDisplay != null) ...[
                  Expanded(
                    child: _buildInfoItem(
                      theme,
                      'Tolerance',
                      widget.toleranceDisplay!,
                      Icons.straighten_rounded,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        // Confirmed by repeat test indicator
        if (widget.confirmedTwice) ...[
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: _foregroundColor.value!.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: _foregroundColor.value!.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.verified_rounded,
                  size: 20,
                  color: _foregroundColor.value,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Confirmed by repeat test',
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: _foregroundColor.value,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Action buttons
        if (widget.onRecheck != null || widget.onDetails != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (widget.onDetails != null) ...[
                TextButton.icon(
                  onPressed: widget.onDetails,
                  icon: const Icon(Icons.info_outline_rounded, size: 18),
                  label: const Text('Details'),
                  style: TextButton.styleFrom(
                    foregroundColor: _foregroundColor.value,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              if (widget.onRecheck != null)
                FilledButton.icon(
                  onPressed: widget.onRecheck,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Re-check Scale'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _foregroundColor.value,
                    foregroundColor: _backgroundColor.value,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildInfoItem(
    ThemeData theme,
    String label,
    String value,
    IconData icon,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: _foregroundColor.value!.withValues(alpha: 0.7),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              label,
              style: theme.textTheme.labelSmall!.copyWith(
                color: _foregroundColor.value!.withValues(alpha: 0.7),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          value,
          style: theme.textTheme.titleMedium!.copyWith(
            fontWeight: FontWeight.w600,
            color: _foregroundColor.value,
            fontFamily: 'Inter',
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Compact status chip for list items, cards, etc.
class ScaleStatusChip extends StatelessWidget {
  final ScaleStatus status;
  final bool showLabel;
  final double height;
  final bool confirmedTwice;
  final bool compact;

  const ScaleStatusChip({
    super.key,
    required this.status,
    this.showLabel = true,
    this.height = 28,
    this.confirmedTwice = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Color backgroundColor;
    Color foregroundColor;

    if (isDark) {
      switch (status) {
        case ScaleStatus.ok:
          backgroundColor = StatusColors.okGreenContainerDark;
          foregroundColor = StatusColors.okGreenLight;
        case ScaleStatus.checkAgain:
          backgroundColor = StatusColors.checkAgainAmberContainerDark;
          foregroundColor = StatusColors.checkAgainAmberLight;
        case ScaleStatus.scaleWrong:
          backgroundColor = StatusColors.scaleWrongRedContainerDark;
          foregroundColor = StatusColors.scaleWrongRedLight;
      }
    } else {
      switch (status) {
        case ScaleStatus.ok:
          backgroundColor = StatusColors.okGreenContainer;
          foregroundColor = StatusColors.okGreenDark;
        case ScaleStatus.checkAgain:
          backgroundColor = StatusColors.checkAgainAmberContainer;
          foregroundColor = StatusColors.checkAgainAmberDark;
        case ScaleStatus.scaleWrong:
          backgroundColor = StatusColors.scaleWrongRedContainer;
          foregroundColor = StatusColors.scaleWrongRedDark;
      }
    }

    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
          color: status.color.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getIcon(status),
            size: 14,
            color: foregroundColor,
          ),
          if (showLabel) ...[
            const SizedBox(width: AppSpacing.xs),
            Text(
              status.label,
              style: theme.textTheme.labelSmall!.copyWith(
                fontWeight: FontWeight.w600,
                color: foregroundColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  IconData _getIcon(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.ok:
        return Icons.check_rounded;
      case ScaleStatus.checkAgain:
        return Icons.warning_rounded;
      case ScaleStatus.scaleWrong:
        return Icons.close_rounded;
    }
  }
}

/// Animated status transition widget — shows previous and new status
class ScaleStatusTransition extends StatefulWidget {
  final ScaleStatus fromStatus;
  final ScaleStatus toStatus;
  final Duration duration;
  final VoidCallback? onComplete;

  const ScaleStatusTransition({
    super.key,
    required this.fromStatus,
    required this.toStatus,
    this.duration = AppDuration.slow,
    this.onComplete,
  });

  @override
  State<ScaleStatusTransition> createState() => _ScaleStatusTransitionState();
}

class _ScaleStatusTransitionState extends State<ScaleStatusTransition>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _rotation;
  late Animation<double> _scale;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);

    _rotation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: AppCurve.springStandard),
    );

    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.3), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 0.3, end: 1.2), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.2, end: 1.0), weight: 30),
    ]).animate(CurvedAnimation(parent: _controller, curve: AppCurve.springStandard));

    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 50),
    ]).animate(_controller);

    _controller.forward().then((_) {
      widget.onComplete?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Stack(
        alignment: Alignment.center,
        children: [
          // Outgoing status (fading out)
          Opacity(
            opacity: _opacity.value,
            child: Transform.scale(
              scale: 2.0 - _scale.value,
              child: Transform.rotate(
                angle: _rotation.value * 3.14,
                child: ScaleStatusChip(
                  status: widget.fromStatus,
                  showLabel: true,
                ),
              ),
            ),
          ),
          // Incoming status (fading in)
          Opacity(
            opacity: 1.0 - _opacity.value,
            child: Transform.scale(
              scale: _scale.value,
              child: Transform.rotate(
                angle: (1.0 - _rotation.value) * 3.14,
                child: ScaleStatusChip(
                  status: widget.toStatus,
                  showLabel: true,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Result summary card with status banner and key metrics
class ScaleCheckResultCard extends StatelessWidget {
  final ScaleStatus status;
  final double weightA;      // Phone weight
  final double weightG;      // Goods weight
  final double weightT;      // Total weight
  final double expectedTotal; // A + G
  final double tolerance;    // Allowed difference
  final double actualDifference; // |T - (A+G)|
  final double ratePerKg;
  final double billAmount;
  final VoidCallback? onRecheck;
  final VoidCallback? onViewBill;
  final VoidCallback? onSave;

  const ScaleCheckResultCard({
    super.key,
    required this.status,
    required this.weightA,
    required this.weightG,
    required this.weightT,
    required this.expectedTotal,
    required this.tolerance,
    required this.actualDifference,
    required this.ratePerKg,
    required this.billAmount,
    this.onRecheck,
    this.onViewBill,
    this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: AppElevation.level1,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status banner
            ScaleStatusBanner(
              status: status,
              weightDisplay: '${weightT.toStringAsFixed(1)} g',
              toleranceDisplay: '±${tolerance.toStringAsFixed(1)} g',
              onRecheck: onRecheck,
              compact: false,
            ),

            const SizedBox(height: AppSpacing.lg),

            // Weight breakdown
            _buildWeightBreakdown(theme),

            const SizedBox(height: AppSpacing.lg),

            // Bill calculation
            _buildBillCalculation(theme),

            // Actions
            if (onViewBill != null || onSave != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onSave != null) ...[
                    OutlinedButton.icon(
                      onPressed: onSave,
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Save Record'),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  if (onViewBill != null)
                    FilledButton.icon(
                      onPressed: onViewBill,
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text('View Bill'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWeightBreakdown(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildWeightItem(
                  theme,
                  'A — Phone',
                  weightA,
                  Icons.phone_android_rounded,
                  theme.colorScheme.primary,
                ),
              ),
              _buildArrow(theme),
              Expanded(
                child: _buildWeightItem(
                  theme,
                  'G — Goods',
                  weightG,
                  Icons.shopping_bag_rounded,
                  theme.colorScheme.tertiary,
                ),
              ),
              _buildArrow(theme),
              Expanded(
                child: _buildWeightItem(
                  theme,
                  'T — Total',
                  weightT,
                  Icons.add_rounded,
                  theme.colorScheme.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(color: theme.colorScheme.outlineVariant),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildComparisonItem(
                theme,
                'Expected (A+G)',
                expectedTotal,
                status == ScaleStatus.ok ? theme.colorScheme.secondary : theme.colorScheme.error,
              ),
              _buildComparisonItem(
                theme,
                'Difference',
                actualDifference,
                actualDifference <= tolerance
                    ? theme.colorScheme.secondary
                    : theme.colorScheme.error,
              ),
              _buildComparisonItem(
                theme,
                'Tolerance',
                tolerance,
                theme.colorScheme.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeightItem(
    ThemeData theme,
    String label,
    double value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, size: 24, color: color),
        const SizedBox(height: AppSpacing.xs),
        Text(
          label,
          style: theme.textTheme.labelSmall!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${value.toStringAsFixed(1)} g',
          style: theme.textTheme.titleMedium!.copyWith(
            fontWeight: FontWeight.w600,
            fontFamily: 'Inter',
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildArrow(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Icon(
        Icons.arrow_forward_rounded,
        color: theme.colorScheme.onSurfaceVariant,
        size: 20,
      ),
    );
  }

  Widget _buildComparisonItem(
    ThemeData theme,
    String label,
    double value,
    Color color,
  ) {
    return Column(
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${value.toStringAsFixed(1)} g',
          style: theme.textTheme.titleMedium!.copyWith(
            fontWeight: FontWeight.w600,
            color: color,
            fontFamily: 'Inter',
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildBillCalculation(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bill Calculation',
            style: theme.textTheme.titleMedium!.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Rate per kg',
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '₹${ratePerKg.toStringAsFixed(2)}',
                style: theme.textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Inter',
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Weight (kg)',
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                (weightG / 1000).toStringAsFixed(3),
                style: theme.textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Inter',
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Divider(color: theme.colorScheme.outlineVariant),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Amount',
                style: theme.textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '₹${billAmount.toStringAsFixed(2)}',
                style: theme.textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                  fontFamily: 'Inter',
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}