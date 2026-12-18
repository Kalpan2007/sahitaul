import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_animations.dart';

/// Guide box overlay for camera scanner screen
/// Shows corner brackets, optional grid, pulsing animation when scanning
/// Includes torch toggle button

/// Guide box configuration
class GuideBoxConfig {
  final double aspectRatio;           // Guide box aspect ratio (width/height)
  final double cornerLength;          // Length of corner brackets
  final double cornerThickness;       // Thickness of corner brackets
  final Color cornerColor;            // Color of corner brackets
  final Color cornerActiveColor;      // Color when actively scanning
  final bool showGrid;                // Show 3x3 grid lines
  final Color gridColor;              // Grid line color
  final bool showCornerLabels;        // Show A, G, T labels
  final double minSize;               // Minimum guide box size
  final double maxSize;               // Maximum guide box size
  final EdgeInsets safeAreaPadding;   // Padding from screen edges

  const GuideBoxConfig({
    this.aspectRatio = 4.0 / 3.0,
    this.cornerLength = 32.0,
    this.cornerThickness = 4.0,
    this.cornerColor = Colors.white,
    this.cornerActiveColor = StatusColors.okGreen,
    this.showGrid = false,
    this.gridColor = Colors.white54,
    this.showCornerLabels = false,
    this.minSize = 200.0,
    this.maxSize = 350.0,
    this.safeAreaPadding = const EdgeInsets.all(AppSpacing.lg),
  });

  GuideBoxConfig copyWith({
    double? aspectRatio,
    double? cornerLength,
    double? cornerThickness,
    Color? cornerColor,
    Color? cornerActiveColor,
    bool? showGrid,
    Color? gridColor,
    bool? showCornerLabels,
    double? minSize,
    double? maxSize,
    EdgeInsets? safeAreaPadding,
  }) {
    return GuideBoxConfig(
      aspectRatio: aspectRatio ?? this.aspectRatio,
      cornerLength: cornerLength ?? this.cornerLength,
      cornerThickness: cornerThickness ?? this.cornerThickness,
      cornerColor: cornerColor ?? this.cornerColor,
      cornerActiveColor: cornerActiveColor ?? this.cornerActiveColor,
      showGrid: showGrid ?? this.showGrid,
      gridColor: gridColor ?? this.gridColor,
      showCornerLabels: showCornerLabels ?? this.showCornerLabels,
      minSize: minSize ?? this.minSize,
      maxSize: maxSize ?? this.maxSize,
      safeAreaPadding: safeAreaPadding ?? this.safeAreaPadding,
    );
  }
}

/// Camera guide box overlay with corner brackets
class GuideBoxOverlay extends StatefulWidget {
  final GuideBoxConfig config;
  final bool isScanning;
  final bool torchAvailable;
  final bool torchOn;
  final VoidCallback? onTorchToggle;
  final VoidCallback? onTap;
  final Widget? topOverlay;
  final Widget? bottomOverlay;
  final String? instructionText;
  final TextStyle? instructionStyle;

  const GuideBoxOverlay({
    super.key,
    this.config = const GuideBoxConfig(),
    this.isScanning = false,
    this.torchAvailable = true,
    this.torchOn = false,
    this.onTorchToggle,
    this.onTap,
    this.topOverlay,
    this.bottomOverlay,
    this.instructionText,
    this.instructionStyle,
  });

  @override
  State<GuideBoxOverlay> createState() => _GuideBoxOverlayState();
}

class _GuideBoxOverlayState extends State<GuideBoxOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  late Animation<Color?> _colorAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: AppDuration.pulse,
      vsync: this,
    );

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _colorAnimation = ColorTween(
      begin: widget.config.cornerColor,
      end: widget.config.cornerActiveColor,
    ).animate(CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));

    if (widget.isScanning) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant GuideBoxOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isScanning != oldWidget.isScanning) {
      if (widget.isScanning) {
        _pulseController.repeat(reverse: true);
      } else {
        _pulseController.stop();
        _pulseController.reset();
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final safeArea = MediaQuery.of(context).padding;

    return GestureDetector(
      onTap: widget.onTap,
      child: Stack(
        children: [
          // Semi-transparent overlay outside guide box
          _buildOverlayMask(context),

          // Guide box with corners and grid
          Center(
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) => Transform.scale(
                scale: widget.isScanning ? _pulseAnimation.value : 1.0,
                child: _buildGuideBox(context),
              ),
            ),
          ),

          // Top overlay (instruction text, etc.)
          if (widget.topOverlay != null)
            Positioned(
              top: safeArea.top + AppSpacing.md,
              left: AppSpacing.md,
              right: AppSpacing.md,
              child: widget.topOverlay!,
            )
          else if (widget.instructionText != null)
            Positioned(
              top: safeArea.top + AppSpacing.md,
              left: AppSpacing.md,
              right: AppSpacing.md,
              child: _buildInstructionText(theme),
            ),

          // Bottom overlay (torch button, etc.)
          if (widget.bottomOverlay != null)
            Positioned(
              bottom: safeArea.bottom + AppSpacing.md,
              left: AppSpacing.md,
              right: AppSpacing.md,
              child: widget.bottomOverlay!,
            )
          else
            Positioned(
              bottom: safeArea.bottom + AppSpacing.md,
              left: AppSpacing.md,
              right: AppSpacing.md,
              child: _buildBottomControls(theme),
            ),
        ],
      ),
    );
  }

  Widget _buildOverlayMask(BuildContext context) {
    final theme = Theme.of(context);
    final config = widget.config;

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;
        final safeLeft = config.safeAreaPadding.left;
        final safeRight = config.safeAreaPadding.right;
        final safeTop = config.safeAreaPadding.top;
        final safeBottom = config.safeAreaPadding.bottom;

        final maxBoxWidth = (screenWidth - safeLeft - safeRight).clamp(
          config.minSize,
          config.maxSize,
        );
        final maxBoxHeight = (screenHeight - safeTop - safeBottom).clamp(
          config.minSize,
          config.maxSize,
        );

        // Calculate box size maintaining aspect ratio
        double boxWidth, boxHeight;
        if (maxBoxWidth / maxBoxHeight > config.aspectRatio) {
          boxHeight = maxBoxHeight;
          boxWidth = boxHeight * config.aspectRatio;
        } else {
          boxWidth = maxBoxWidth;
          boxHeight = boxWidth / config.aspectRatio;
        }

        final left = (screenWidth - boxWidth) / 2;
        final top = (screenHeight - boxHeight) / 2;
        final right = left + boxWidth;
        final bottom = top + boxHeight;

        return Stack(
          children: [
            // Top mask
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: top,
              child: Container(color: Colors.black.withValues(alpha: 0.5)),
            ),
            // Bottom mask
            Positioned(
              top: bottom,
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(color: Colors.black.withValues(alpha: 0.5)),
            ),
            // Left mask
            Positioned(
              top: top,
              left: 0,
              bottom: screenHeight - bottom,
              right: screenWidth - left,
              child: Container(color: Colors.black.withValues(alpha: 0.5)),
            ),
            // Right mask
            Positioned(
              top: top,
              left: right,
              bottom: screenHeight - bottom,
              right: 0,
              child: Container(color: Colors.black.withValues(alpha: 0.5)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGuideBox(BuildContext context) {
    final config = widget.config;
    final color = _colorAnimation.value ?? config.cornerColor;

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;
        final safeLeft = config.safeAreaPadding.left;
        final safeRight = config.safeAreaPadding.right;
        final safeTop = config.safeAreaPadding.top;
        final safeBottom = config.safeAreaPadding.bottom;

        final maxBoxWidth = (screenWidth - safeLeft - safeRight).clamp(
          config.minSize,
          config.maxSize,
        );
        final maxBoxHeight = (screenHeight - safeTop - safeBottom).clamp(
          config.minSize,
          config.maxSize,
        );

        double boxWidth, boxHeight;
        if (maxBoxWidth / maxBoxHeight > config.aspectRatio) {
          boxHeight = maxBoxHeight;
          boxWidth = boxHeight * config.aspectRatio;
        } else {
          boxWidth = maxBoxWidth;
          boxHeight = boxWidth / config.aspectRatio;
        }

        return SizedBox(
          width: boxWidth,
          height: boxHeight,
          child: Stack(
            children: [
              // Corner brackets
              ..._buildCorners(boxWidth, boxHeight, color),

              // Grid lines
              if (config.showGrid) _buildGrid(boxWidth, boxHeight),

              // Corner labels (A, G, T)
              if (config.showCornerLabels) _buildCornerLabels(boxWidth, boxHeight),

              // Border
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: color.withValues(alpha: 0.5),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildCorners(double width, double height, Color color) {
    final config = widget.config;
    final l = config.cornerLength;
    final t = config.cornerThickness;

    return [
      // Top-left
      Positioned(
        top: 0,
        left: 0,
        child: CustomPaint(
          size: Size(l, l),
          painter: _CornerPainter(
            corner: _CornerType.topLeft,
            length: l,
            thickness: t,
            color: color,
          ),
        ),
      ),
      // Top-right
      Positioned(
        top: 0,
        right: 0,
        child: CustomPaint(
          size: Size(l, l),
          painter: _CornerPainter(
            corner: _CornerType.topRight,
            length: l,
            thickness: t,
            color: color,
          ),
        ),
      ),
      // Bottom-left
      Positioned(
        bottom: 0,
        left: 0,
        child: CustomPaint(
          size: Size(l, l),
          painter: _CornerPainter(
            corner: _CornerType.bottomLeft,
            length: l,
            thickness: t,
            color: color,
          ),
        ),
      ),
      // Bottom-right
      Positioned(
        bottom: 0,
        right: 0,
        child: CustomPaint(
          size: Size(l, l),
          painter: _CornerPainter(
            corner: _CornerType.bottomRight,
            length: l,
            thickness: t,
            color: color,
          ),
        ),
      ),
    ];
  }

  Widget _buildGrid(double width, double height) {
    final config = widget.config;

    return Positioned.fill(
      child: CustomPaint(
        painter: _GridPainter(
          color: config.gridColor,
          divisions: 3,
        ),
      ),
    );
  }

  Widget _buildCornerLabels(double width, double height) {
    final config = widget.config;
    final labelStyle = TextStyle(
      color: config.cornerColor,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      fontFamily: 'Inter',
      shadows: [
        Shadow(
          color: Colors.black.withValues(alpha: 0.7),
          offset: const Offset(0, 1),
          blurRadius: 2,
        ),
      ],
    );

    return Stack(
      children: [
        // A (Phone weight) - top-left area
        Positioned(
          top: config.cornerLength + 8,
          left: config.cornerLength + 8,
          child: Text('A', style: labelStyle),
        ),
        // G (Goods weight) - top-right area
        Positioned(
          top: config.cornerLength + 8,
          right: config.cornerLength + 8,
          child: Text('G', style: labelStyle),
        ),
        // T (Total) - bottom center
        Positioned(
          bottom: config.cornerLength + 8,
          left: 0,
          right: 0,
          child: Center(child: Text('T', style: labelStyle)),
        ),
      ],
    );
  }

  Widget _buildInstructionText(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Text(
          widget.instructionText!,
          style: widget.instructionStyle ??
              theme.textTheme.bodyMedium!.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildBottomControls(ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Torch toggle
        if (widget.torchAvailable)
          _TorchButton(
            isOn: widget.torchOn,
            onPressed: widget.onTorchToggle,
            size: AppTouchTarget.comfortable,
          )
        else
          SizedBox(width: AppTouchTarget.comfortable, height: AppTouchTarget.comfortable),

        // Center placeholder for alignment
        const Spacer(),

        // Placeholder for symmetry (could add gallery access, settings, etc.)
        SizedBox(width: AppTouchTarget.comfortable, height: AppTouchTarget.comfortable),
      ],
    );
  }
}

/// Corner type enumeration
enum _CornerType {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
}

/// Corner bracket painter
class _CornerPainter extends CustomPainter {
  final _CornerType corner;
  final double length;
  final double thickness;
  final Color color;

  const _CornerPainter({
    required this.corner,
    required this.length,
    required this.thickness,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path();

    switch (corner) {
      case _CornerType.topLeft:
        path.moveTo(0, length);
        path.lineTo(0, 0);
        path.lineTo(length, 0);
        break;
      case _CornerType.topRight:
        path.moveTo(length, length);
        path.lineTo(length, 0);
        path.lineTo(0, 0);
        break;
      case _CornerType.bottomLeft:
        path.moveTo(0, 0);
        path.lineTo(0, length);
        path.lineTo(length, length);
        break;
      case _CornerType.bottomRight:
        path.moveTo(0, 0);
        path.lineTo(length, 0);
        path.lineTo(length, length);
        break;
    }

    canvas.drawPath(path, paint);

    // Add subtle glow effect
    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.3)
      ..strokeWidth = thickness + 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    canvas.drawPath(path, glowPaint);
  }

  @override
  bool shouldRepaint(covariant _CornerPainter oldDelegate) {
    return oldDelegate.corner != corner ||
        oldDelegate.length != length ||
        oldDelegate.thickness != thickness ||
        oldDelegate.color != color;
  }
}

/// Grid painter (3x3 rule of thirds)
class _GridPainter extends CustomPainter {
  final Color color;
  final int divisions;

  const _GridPainter({required this.color, this.divisions = 3});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    // Vertical lines
    for (int i = 1; i < divisions; i++) {
      final x = size.width * i / divisions;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Horizontal lines
    for (int i = 1; i < divisions; i++) {
      final y = size.height * i / divisions;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.divisions != divisions;
  }
}

/// Torch/flashlight toggle button
class _TorchButton extends StatefulWidget {
  final bool isOn;
  final VoidCallback? onPressed;
  final double size;

  const _TorchButton({
    required this.isOn,
    this.onPressed,
    required this.size,
  });

  @override
  State<_TorchButton> createState() => _TorchButtonState();
}

class _TorchButtonState extends State<_TorchButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppDuration.keypadPress,
      vsync: this,
    );
    _scale = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(parent: _controller, curve: AppCurve.keypad),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    _controller.forward();
  }

  void _onTapUp(TapUpDetails details) {
    _controller.reverse();
    widget.onPressed?.call();
  }

  void _onTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) => Transform.scale(
          scale: _scale.value,
          child: child,
        ),
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.isOn
                ? theme.colorScheme.secondaryContainer
                : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.9),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
              if (widget.isOn)
                BoxShadow(
                  color: theme.colorScheme.secondary.withValues(alpha: 0.4),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
            ],
            border: Border.all(
              color: widget.isOn
                  ? theme.colorScheme.secondary
                  : theme.colorScheme.outlineVariant,
              width: 2,
            ),
          ),
          child: Center(
            child: Icon(
              widget.isOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              size: AppIconSize.lg,
              color: widget.isOn
                  ? theme.colorScheme.secondary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen camera scanner screen scaffold
class CameraScannerScaffold extends StatelessWidget {
  final Widget cameraPreview;
  final GuideBoxOverlay guideBoxOverlay;
  final Widget? topBar;
  final Widget? bottomBar;
  final Color backgroundColor;

  const CameraScannerScaffold({
    super.key,
    required this.cameraPreview,
    required this.guideBoxOverlay,
    this.topBar,
    this.bottomBar,
    this.backgroundColor = Colors.black,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: Stack(
        children: [
          // Camera preview
          Positioned.fill(child: cameraPreview),

          // Guide box overlay
          guideBoxOverlay,

          // Top bar
          if (topBar != null)
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: topBar!,
              ),
            ),

          // Bottom bar
          if (bottomBar != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: bottomBar!,
              ),
            ),
        ],
      ),
    );
  }
}

/// Animated scanning line (moves up and down inside guide box)
class ScanningLine extends StatefulWidget {
  final double width;
  final Color color;
  final Duration duration;
  final double thickness;

  const ScanningLine({
    super.key,
    required this.width,
    this.color = StatusColors.okGreen,
    this.duration = AppDuration.pulse,
    this.thickness = 2.0,
  });

  @override
  State<ScanningLine> createState() => _ScanningLineState();
}

class _ScanningLineState extends State<ScanningLine>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _position;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this)
      ..repeat(reverse: true);
    _position = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _position,
      builder: (context, child) => Positioned(
        top: widget.width * _position.value - widget.thickness / 2,
        left: 0,
        right: 0,
        child: Container(
          height: widget.thickness,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                widget.color.withValues(alpha: 0.0),
                widget.color,
                widget.color.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.5),
                blurRadius: 8,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Guide box with integrated scanning line
class GuideBoxWithScanner extends StatelessWidget {
  final GuideBoxConfig config;
  final bool isScanning;
  final bool torchAvailable;
  final bool torchOn;
  final VoidCallback? onTorchToggle;
  final String? instructionText;

  const GuideBoxWithScanner({
    super.key,
    this.config = const GuideBoxConfig(),
    this.isScanning = false,
    this.torchAvailable = true,
    this.torchOn = false,
    this.onTorchToggle,
    this.instructionText,
  });

  @override
  Widget build(BuildContext context) {
    return GuideBoxOverlay(
      config: config.copyWith(showGrid: true),
      isScanning: isScanning,
      torchAvailable: torchAvailable,
      torchOn: torchOn,
      onTorchToggle: onTorchToggle,
      instructionText: instructionText ??
          (isScanning
              ? 'Scanning… hold steady'
              : 'Align the scale display within the frame'),
    );
  }
}