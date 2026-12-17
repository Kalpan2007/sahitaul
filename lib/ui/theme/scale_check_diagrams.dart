import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_animations.dart';

/// Scale check visual diagrams for the 3-step process:
/// A — Phone alone on scale pan
/// G — Goods bag alone on scale pan
/// T — Phone on top of goods bag (total)
///
/// Animated transitions between steps with clear line-art icons

/// Enum for the three scale check steps
enum ScaleCheckStep {
  aPhoneOnly('A', 'Phone Only', 'Keep phone on scale pan'),
  bGoodsOnly('G', 'Goods Only', 'Keep goods bag on scale pan'),
  cTotal('T', 'Total (Phone + Goods)', 'Keep phone ON goods bag');

  const ScaleCheckStep(this.label, this.title, this.instruction);
  final String label;
  final String title;
  final String instruction;
}

/// Animated step indicator (A → G → T)
class ScaleCheckStepIndicator extends StatefulWidget {
  final ScaleCheckStep currentStep;
  final Duration duration;
  final Curve curve;
  final double size;
  final VoidCallback? onTap;

  const ScaleCheckStepIndicator({
    super.key,
    required this.currentStep,
    this.duration = AppDuration.normal,
    this.curve = AppCurve.standard,
    this.size = 80,
    this.onTap,
  });

  @override
  State<ScaleCheckStepIndicator> createState() => _ScaleCheckStepIndicatorState();
}

class _ScaleCheckStepIndicatorState extends State<ScaleCheckStepIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;
  late Animation<double> _rotation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);
    _scale = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: widget.curve),
    );
    _rotation = Tween<double>(begin: 0.1, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: widget.curve),
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant ScaleCheckStepIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentStep != widget.currentStep) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Determine color based on step
    Color stepColor;
    switch (widget.currentStep) {
      case ScaleCheckStep.aPhoneOnly:
        stepColor = colorScheme.primary;
      case ScaleCheckStep.bGoodsOnly:
        stepColor = colorScheme.tertiary;
      case ScaleCheckStep.cTotal:
        stepColor = colorScheme.secondary;
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.scale(
        scale: _scale.value,
        child: Transform.rotate(
          angle: _rotation.value * 0.1,
          child: GestureDetector(
            onTap: widget.onTap,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Step letter circle
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: stepColor,
                    boxShadow: [
                      BoxShadow(
                        color: stepColor.withValues(alpha: 0.3),
                        blurRadius: 16,
                        spreadRadius: 2,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      widget.currentStep.label,
                      style: theme.textTheme.headlineLarge!.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: widget.size * 0.45,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                // Step title
                Text(
                  widget.currentStep.title,
                  style: theme.textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                // Instruction
                Text(
                  widget.currentStep.instruction,
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Scale pan diagram — shows the scale platform with items
class ScalePanDiagram extends StatefulWidget {
  final ScaleCheckStep step;
  final Duration duration;
  final Curve curve;
  final double width;
  final double height;
  final bool showLabels;
  final bool animate;

  const ScalePanDiagram({
    super.key,
    required this.step,
    this.duration = AppDuration.normal,
    this.curve = AppCurve.standard,
    this.width = 200,
    this.height = 160,
    this.showLabels = true,
    this.animate = true,
  });

  @override
  State<ScalePanDiagram> createState() => _ScalePanDiagramState();
}

class _ScalePanDiagramState extends State<ScalePanDiagram>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late List<Animation<Offset>> _positionAnimations;
  late List<Animation<double>> _opacityAnimations;
  late List<Animation<double>> _scaleAnimations;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);

    final itemCount = _getItemCount(widget.step);
    _positionAnimations = List.generate(itemCount, (index) {
      return Tween<Offset>(
        begin: const Offset(0, 0.5), // Start from below
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Interval(
            (index * 0.15).clamp(0.0, 1.0),
            ((index * 0.15) + 0.6).clamp(0.0, 1.0),
            curve: widget.curve,
          ),
        ),
      );
    });

    _opacityAnimations = List.generate(itemCount, (index) {
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Interval(
            (index * 0.15).clamp(0.0, 1.0),
            ((index * 0.15) + 0.4).clamp(0.0, 1.0),
            curve: Curves.easeOut,
          ),
        ),
      );
    });

    _scaleAnimations = List.generate(itemCount, (index) {
      return Tween<double>(begin: 0.7, end: 1.0).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Interval(
            (index * 0.15).clamp(0.0, 1.0),
            ((index * 0.15) + 0.5).clamp(0.0, 1.0),
            curve: AppCurve.springGentle,
          ),
        ),
      );
    });

    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant ScalePanDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step != widget.step && widget.animate) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _getItemCount(ScaleCheckStep step) {
    switch (step) {
      case ScaleCheckStep.aPhoneOnly:
        return 1;
      case ScaleCheckStep.bGoodsOnly:
        return 1;
      case ScaleCheckStep.cTotal:
        return 2;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Scale base/body
          _buildScaleBase(colorScheme),
          // Scale pan
          _buildScalePan(colorScheme),
          // Items on pan
          ..._buildItems(colorScheme),
          // Weight display
          if (widget.showLabels) _buildWeightLabel(colorScheme),
        ],
      ),
    );
  }

  Widget _buildScaleBase(ColorScheme colorScheme) {
    return Positioned(
      bottom: 0,
      child: Container(
        width: widget.width * 0.3,
        height: widget.height * 0.15,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: colorScheme.outline.withValues(alpha: 0.3),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: widget.width * 0.15,
            height: widget.height * 0.08,
            decoration: BoxDecoration(
              color: colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScalePan(ColorScheme colorScheme) {
    return Positioned(
      bottom: widget.height * 0.12,
      child: Container(
        width: widget.width * 0.85,
        height: widget.height * 0.04,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: colorScheme.outline.withValues(alpha: 0.4),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.15),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
            BoxShadow(
              color: colorScheme.primary.withValues(alpha: 0.1),
              blurRadius: 12,
              offset: const Offset(0, -2),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildItems(ColorScheme colorScheme) {
    final panY = widget.height * 0.12; // Distance from bottom to pan
    final panTop = widget.height - panY - widget.height * 0.02; // Top of pan

    switch (widget.step) {
      case ScaleCheckStep.aPhoneOnly:
        return [
          _buildPhoneItem(
            colorScheme,
            index: 0,
            bottom: panY + widget.height * 0.02,
            left: (widget.width - _phoneWidth) / 2,
          ),
        ];
      case ScaleCheckStep.bGoodsOnly:
        return [
          _buildGoodsBagItem(
            colorScheme,
            index: 0,
            bottom: panY + widget.height * 0.02,
            left: (widget.width - _goodsWidth) / 2,
          ),
        ];
      case ScaleCheckStep.cTotal:
        return [
          _buildGoodsBagItem(
            colorScheme,
            index: 0,
            bottom: panY + widget.height * 0.02,
            left: (widget.width - _goodsWidth) / 2,
          ),
          _buildPhoneItem(
            colorScheme,
            index: 1,
            bottom: panY + widget.height * 0.02 + _goodsHeight,
            left: (widget.width - _phoneWidth) / 2,
          ),
        ];
    }
  }

  // Phone dimensions
  static const double _phoneWidth = 60.0;
  static const double _phoneHeight = 110.0;

  Widget _buildPhoneItem(
    ColorScheme colorScheme, {
    required int index,
    required double bottom,
    required double left,
  }) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Positioned(
        bottom: bottom + _positionAnimations[index].value.dy * 30,
        left: left + _positionAnimations[index].value.dx * 30,
        child: Opacity(
          opacity: _opacityAnimations[index].value,
          child: Transform.scale(
            scale: _scaleAnimations[index].value,
            child: _PhoneIcon(
              colorScheme: colorScheme,
              width: _phoneWidth,
              height: _phoneHeight,
            ),
          ),
        ),
      ),
    );
  }

  // Goods bag dimensions
  static const double _goodsWidth = 80.0;
  static const double _goodsHeight = 70.0;

  Widget _buildGoodsBagItem(
    ColorScheme colorScheme, {
    required int index,
    required double bottom,
    required double left,
  }) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Positioned(
        bottom: bottom + _positionAnimations[index].value.dy * 30,
        left: left + _positionAnimations[index].value.dx * 30,
        child: Opacity(
          opacity: _opacityAnimations[index].value,
          child: Transform.scale(
            scale: _scaleAnimations[index].value,
            child: _GoodsBagIcon(
              colorScheme: colorScheme,
              width: _goodsWidth,
              height: _goodsHeight,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeightLabel(ColorScheme colorScheme) {
    String label;
    switch (widget.step) {
      case ScaleCheckStep.aPhoneOnly:
        label = 'Weight A';
      case ScaleCheckStep.bGoodsOnly:
        label = 'Weight G';
      case ScaleCheckStep.cTotal:
        label = 'Weight T (A + G)';
    }

    return Positioned(
      top: 8,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

/// Phone icon — simple line art
class _PhoneIcon extends StatelessWidget {
  final ColorScheme colorScheme;
  final double width;
  final double height;

  const _PhoneIcon({
    required this.colorScheme,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _PhonePainter(colorScheme: colorScheme),
    );
  }
}

class _PhonePainter extends CustomPainter {
  final ColorScheme colorScheme;

  _PhonePainter({required this.colorScheme});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = colorScheme.primary
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = colorScheme.primary.withValues(alpha: 0.1);

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
      Radius.circular(size.width * 0.2),
    );

    // Phone body fill
    canvas.drawRRect(rrect, fillPaint);
    // Phone body outline
    canvas.drawRRect(rrect, paint);

    // Screen
    final screenRect = Rect.fromLTWH(
      size.width * 0.15,
      size.height * 0.12,
      size.width * 0.7,
      size.height * 0.7,
    );
    final screenRRect = RRect.fromRectAndRadius(
      screenRect,
      Radius.circular(size.width * 0.1),
    );
    canvas.drawRRect(screenRRect, fillPaint);
    canvas.drawRRect(screenRRect, paint);

    // Camera notch (small circle at top)
    canvas.drawCircle(
      Offset(size.width / 2, size.height * 0.06),
      size.width * 0.04,
      paint..style = PaintingStyle.fill,
    );

    // Home indicator (bottom)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.35,
          size.height * 0.88,
          size.width * 0.3,
          size.height * 0.04,
        ),
        Radius.circular(size.height * 0.02),
      ),
      paint..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Goods bag icon — simple line art
class _GoodsBagIcon extends StatelessWidget {
  final ColorScheme colorScheme;
  final double width;
  final double height;

  const _GoodsBagIcon({
    required this.colorScheme,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _GoodsBagPainter(colorScheme: colorScheme),
    );
  }
}

class _GoodsBagPainter extends CustomPainter {
  final ColorScheme colorScheme;

  _GoodsBagPainter({required this.colorScheme});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = colorScheme.tertiary
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = colorScheme.tertiary.withValues(alpha: 0.1);

    // Bag body (rounded bottom rectangle)
    final bagRect = Rect.fromLTWH(
      size.width * 0.1,
      size.height * 0.15,
      size.width * 0.8,
      size.height * 0.75,
    );
    final bagRRect = RRect.fromRectAndCorners(
      bagRect,
      bottomLeft: Radius.circular(size.width * 0.15),
      bottomRight: Radius.circular(size.width * 0.15),
    );
    canvas.drawRRect(bagRRect, fillPaint);
    canvas.drawRRect(bagRRect, paint);

    // Bag handles (two arcs at top)
    final handlePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = colorScheme.tertiary
      ..strokeCap = StrokeCap.round;

    // Left handle
    canvas.drawArc(
      Rect.fromLTWH(
        size.width * 0.15,
        size.height * 0.0,
        size.width * 0.3,
        size.height * 0.3,
      ),
      3.14,
      -3.14,
      false,
      handlePaint,
    );

    // Right handle
    canvas.drawArc(
      Rect.fromLTWH(
        size.width * 0.55,
        size.height * 0.0,
        size.width * 0.3,
        size.height * 0.3,
      ),
      3.14,
      -3.14,
      false,
      handlePaint,
    );

    // Contents indication (dots inside)
    final dotPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = colorScheme.tertiary.withValues(alpha: 0.6);

    for (int i = 0; i < 3; i++) {
      for (int j = 0; j < 2; j++) {
        canvas.drawCircle(
          Offset(
            size.width * 0.25 + i * size.width * 0.2,
            size.height * 0.35 + j * size.height * 0.2,
          ),
          size.width * 0.04,
          dotPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Compact step progress indicator (horizontal A—G—T)
class ScaleCheckProgress extends StatelessWidget {
  final ScaleCheckStep currentStep;
  final double stepSize;
  final double spacing;

  const ScaleCheckProgress({
    super.key,
    required this.currentStep,
    this.stepSize = 40,
    this.spacing = 16,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final steps = ScaleCheckStep.values;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: steps.asMap().entries.map((entry) {
        final index = entry.key;
        final step = entry.value;
        final isActive = step == currentStep;
        final isCompleted = steps.indexOf(currentStep) > index;

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StepCircle(
              step: step,
              isActive: isActive,
              isCompleted: isCompleted,
              size: stepSize,
            ),
            if (index < steps.length - 1)
              _StepConnector(
                isCompleted: isCompleted,
                colorScheme: colorScheme,
                width: spacing,
              ),
          ],
        );
      }).toList(),
    );
  }
}

class _StepCircle extends StatelessWidget {
  final ScaleCheckStep step;
  final bool isActive;
  final bool isCompleted;
  final double size;

  const _StepCircle({
    required this.step,
    required this.isActive,
    required this.isCompleted,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    Color backgroundColor;
    Color foregroundColor;
    double borderWidth = 2;

    if (isCompleted) {
      backgroundColor = colorScheme.secondary;
      foregroundColor = colorScheme.onSecondary;
    } else if (isActive) {
      backgroundColor = colorScheme.primary;
      foregroundColor = colorScheme.onPrimary;
      borderWidth = 3;
    } else {
      backgroundColor = colorScheme.surfaceContainerHighest;
      foregroundColor = colorScheme.onSurfaceVariant;
    }

    return AnimatedContainer(
      duration: AppDuration.normal,
      curve: AppCurve.standard,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor,
        border: Border.all(
          color: isActive ? colorScheme.primary : colorScheme.outlineVariant,
          width: borderWidth,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: 0.3),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Center(
        child: isCompleted
            ? Icon(
                Icons.check_rounded,
                size: size * 0.5,
                color: foregroundColor,
              )
            : Text(
                step.label,
                style: theme.textTheme.titleLarge!.copyWith(
                  color: foregroundColor,
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.45,
                ),
              ),
      ),
    );
  }
}

class _StepConnector extends StatelessWidget {
  final bool isCompleted;
  final ColorScheme colorScheme;
  final double width;

  const _StepConnector({
    required this.isCompleted,
    required this.colorScheme,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppDuration.normal,
      curve: AppCurve.standard,
      width: width,
      height: 3,
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: isCompleted ? colorScheme.secondary : colorScheme.outlineVariant,
        borderRadius: BorderRadius.circular(1.5),
      ),
    );
  }
}

/// Full screen scale check guide with animated diagrams
class ScaleCheckGuide extends StatefulWidget {
  final ScaleCheckStep currentStep;
  final ValueChanged<ScaleCheckStep>? onStepChanged;
  final bool showNavigation;

  const ScaleCheckGuide({
    super.key,
    required this.currentStep,
    this.onStepChanged,
    this.showNavigation = true,
  });

  @override
  State<ScaleCheckGuide> createState() => _ScaleCheckGuideState();
}

class _ScaleCheckGuideState extends State<ScaleCheckGuide>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppDuration.scaleCheckStep,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: AppCurve.enter),
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant ScaleCheckGuide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentStep != widget.currentStep) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final steps = ScaleCheckStep.values;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => FadeTransition(
        opacity: _fadeAnimation,
        child: SlideTransition(
          position: _slideAnimation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Progress indicator
              ScaleCheckProgress(
                currentStep: widget.currentStep,
                stepSize: 48,
                spacing: 20,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Main diagram
              ScalePanDiagram(
                step: widget.currentStep,
                width: 280,
                height: 200,
                animate: true,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Instruction text
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Step ${widget.currentStep.label}',
                      style: theme.textTheme.titleMedium!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      widget.currentStep.instruction,
                      style: theme.textTheme.bodyLarge!.copyWith(
                        color: colorScheme.onSurface,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              // Navigation buttons
              if (widget.showNavigation && widget.onStepChanged != null) ...[
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    // Previous step
                    if (widget.currentStep != steps.first)
                      OutlinedButton.icon(
                        onPressed: () => widget.onStepChanged!(
                          steps[steps.indexOf(widget.currentStep) - 1],
                        ),
                        icon: const Icon(Icons.chevron_left_rounded),
                        label: const Text('Previous'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.md,
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),

                    // Next step
                    if (widget.currentStep != steps.last)
                      FilledButton.icon(
                        onPressed: () => widget.onStepChanged!(
                          steps[steps.indexOf(widget.currentStep) + 1],
                        ),
                        icon: const Icon(Icons.chevron_right_rounded),
                        label: const Text('Next'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.md,
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}