import 'package:flutter/material.dart';

/// SahiTaul animation system
/// Standard durations, curves, and pre-built animation helpers
/// Smooth, tactile micro-animations for Apple-grade feel

/// Standard animation durations
class AppDuration {
  const AppDuration();

  static const Duration instant = Duration(milliseconds: 0);
  static const Duration fast = Duration(milliseconds: 150);    // Micro-interactions
  static const Duration normal = Duration(milliseconds: 250);  // Standard transitions
  static const Duration slow = Duration(milliseconds: 350);    // Page transitions, modals
  static const Duration slower = Duration(milliseconds: 500);  // Complex sequences
  static const Duration slowest = Duration(milliseconds: 700); // Full screen transitions

  // Semantic aliases
  static const Duration buttonPress = fast;       // 150ms - button tap feedback
  static const Duration keypadPress = Duration(milliseconds: 80); // 80ms - keypad key
  static const Duration toast = normal;           // 250ms - toast in/out
  static const Duration snackbar = normal;        // 250ms - snackbar
  static const Duration dialog = normal;          // 250ms - dialog
  static const Duration bottomSheet = slow;       // 350ms - bottom sheet
  static const Duration page = slow;              // 350ms - page route
  static const Duration scaleCheckStep = normal;  // 250ms - step transition
  static const Duration pulse = Duration(milliseconds: 1000); // 1s - scanning pulse
  static const Duration shimmer = Duration(milliseconds: 1500); // 1.5s - shimmer
}

/// Standard animation curves
class AppCurve {
  const AppCurve();

  // Material 3 standard curves
  static const Curve ease = Curves.ease;                    // Default
  static const Curve easeIn = Curves.easeIn;                // Entering
  static const Curve easeOut = Curves.easeOut;              // Exiting (preferred)
  static const Curve easeInOut = Curves.easeInOut;          // Through-motion

  // Custom refined curves for Apple-grade feel
  static const Curve easeOutCubic = Cubic(0.33, 0.66, 0.66, 1.0);
  static const Curve easeOutQuart = Cubic(0.25, 0.46, 0.45, 0.94);
  static const Curve easeOutExpo = Cubic(0.19, 1.0, 0.22, 1.0);
  static const Curve easeInOutCubic = Cubic(0.65, 0.05, 0.36, 1.0);
  static const Curve easeInOutQuart = Cubic(0.77, 0.0, 0.175, 1.0);
  static const Curve easeInOutExpo = Cubic(1.0, 0.0, 0.0, 1.0);

  // Spring-like curves (for tactile feel)
  static const Curve springGentle = Cubic(0.34, 1.56, 0.64, 1.0);
  static const Curve springStandard = Cubic(0.175, 0.885, 0.32, 1.275);
  static const Curve springBouncy = Cubic(0.68, -0.55, 0.265, 1.55);

  // Semantic aliases
  static const Curve standard = easeOutCubic;       // Default for most transitions
  static const Curve enter = easeOutQuart;          // Elements entering
  static const Curve exit = easeInOutCubic;         // Elements exiting
  static const Curve emphasize = springGentle;      // Important state changes
  static const Curve press = Cubic(0.4, 0.0, 0.2, 1.0); // Button press (fast decel)
  static const Curve keypad = Cubic(0.4, 0.0, 0.2, 1.0); // Keypad key press
}

/// Pre-built animation helpers
class AppAnimations {
  AppAnimations._();

  /// AnimatedContainer with standard duration & curve
  static Widget animatedContainer({
    required Widget child,
    required Duration duration,
    Curve curve = AppCurve.standard,
    double? width,
    double? height,
    EdgeInsetsGeometry? padding,
    Decoration? decoration,
    Decoration? foregroundDecoration,
    AlignmentGeometry? alignment,
    Matrix4? transform,
    Color? color,
  }) {
    return AnimatedContainer(
      duration: duration,
      curve: curve,
      width: width,
      height: height,
      padding: padding,
      decoration: decoration,
      foregroundDecoration: foregroundDecoration,
      alignment: alignment,
      transform: transform,
      color: color,
      child: child,
    );
  }

  /// AnimatedSwitcher with standard transition
  static Widget animatedSwitcher({
    required Widget child,
    Duration duration = AppDuration.normal,
    Curve curve = AppCurve.standard,
    Widget Function(Widget, Animation<double>)? transitionBuilder,
  }) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: curve,
      switchOutCurve: curve,
      transitionBuilder: transitionBuilder ??
          (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(scale: animation, child: child),
              ),
      child: child,
    );
  }

  /// Scale on tap (for buttons, keypad keys)
  static Widget scaleOnTap({
    required Widget child,
    required VoidCallback onTap,
    double scaleFactor = 0.95,
    Duration duration = AppDuration.fast,
    Curve curve = AppCurve.press,
    VoidCallback? onLongPress,
  }) {
    return _ScaleOnTap(
      child: child,
      onTap: onTap,
      scaleFactor: scaleFactor,
      duration: duration,
      curve: curve,
      onLongPress: onLongPress,
    );
  }

  /// Fade in/out
  static Widget fadeIn({
    required Widget child,
    Duration duration = AppDuration.normal,
    Curve curve = AppCurve.enter,
    bool initiallyVisible = false,
  }) {
    return _FadeIn(
      child: child,
      duration: duration,
      curve: curve,
      initiallyVisible: initiallyVisible,
    );
  }

  /// Slide up from bottom (for bottom sheets, modals)
  static Widget slideUp({
    required Widget child,
    Duration duration = AppDuration.slow,
    Curve curve = AppCurve.enter,
    double beginOffset = 1.0,
  }) {
    return _SlideUp(
      child: child,
      duration: duration,
      curve: curve,
      beginOffset: beginOffset,
    );
  }

  /// Slide in from left/right (for page transitions)
  static Widget slideHorizontal({
    required Widget child,
    Duration duration = AppDuration.page,
    Curve curve = AppCurve.standard,
    bool fromRight = true,
  }) {
    return _SlideHorizontal(
      child: child,
      duration: duration,
      curve: curve,
      fromRight: fromRight,
    );
  }

  /// Pulse animation (for scanning indicator)
  static Widget pulse({
    required Widget child,
    Duration duration = AppDuration.pulse,
    double minScale = 0.95,
    double maxScale = 1.05,
    Color? color,
  }) {
    return _Pulse(
      child: child,
      duration: duration,
      minScale: minScale,
      maxScale: maxScale,
      color: color,
    );
  }

  /// Shimmer loading placeholder
  static Widget shimmer({
    required Widget child,
    Duration duration = AppDuration.shimmer,
    Color? baseColor,
    Color? highlightColor,
  }) {
    return _Shimmer(
      child: child,
      duration: duration,
      baseColor: baseColor,
      highlightColor: highlightColor,
    );
  }

  /// Staggered children animation (for lists, grids)
  static Widget staggeredList({
    required List<Widget> children,
    Duration duration = AppDuration.normal,
    Curve curve = AppCurve.standard,
    Duration delay = const Duration(milliseconds: 50),
    Axis direction = Axis.vertical,
  }) {
    return _StaggeredList(
      children: children,
      duration: duration,
      curve: curve,
      delay: delay,
      direction: direction,
    );
  }
}

/// Scale on tap widget
class _ScaleOnTap extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double scaleFactor;
  final Duration duration;
  final Curve curve;
  final VoidCallback? onLongPress;

  const _ScaleOnTap({
    required this.child,
    required this.onTap,
    required this.scaleFactor,
    required this.duration,
    required this.curve,
    this.onLongPress,
  });

  @override
  State<_ScaleOnTap> createState() => _ScaleOnTapState();
}

class _ScaleOnTapState extends State<_ScaleOnTap> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
    _scale = Tween<double>(begin: 1.0, end: widget.scaleFactor).animate(
      CurvedAnimation(parent: _controller, curve: widget.curve),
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
    widget.onTap();
  }

  void _onTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onLongPress: widget.onLongPress,
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) => Transform.scale(
          scale: _scale.value,
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Fade in widget
class _FadeIn extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Curve curve;
  final bool initiallyVisible;

  const _FadeIn({
    required this.child,
    required this.duration,
    required this.curve,
    required this.initiallyVisible,
  });

  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: widget.curve),
    );
    if (widget.initiallyVisible) {
      _controller.forward();
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _opacity, child: widget.child);
  }
}

/// Slide up widget
class _SlideUp extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Curve curve;
  final double beginOffset;

  const _SlideUp({
    required this.child,
    required this.duration,
    required this.curve,
    required this.beginOffset,
  });

  @override
  State<_SlideUp> createState() => _SlideUpState();
}

class _SlideUpState extends State<_SlideUp> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);
    _offset = Tween<Offset>(
      begin: Offset(0, widget.beginOffset),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: widget.curve));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(position: _offset, child: widget.child);
  }
}

/// Slide horizontal widget
class _SlideHorizontal extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Curve curve;
  final bool fromRight;

  const _SlideHorizontal({
    required this.child,
    required this.duration,
    required this.curve,
    required this.fromRight,
  });

  @override
  State<_SlideHorizontal> createState() => _SlideHorizontalState();
}

class _SlideHorizontalState extends State<_SlideHorizontal> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);
    _offset = Tween<Offset>(
      begin: Offset(widget.fromRight ? 1.0 : -1.0, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: widget.curve));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(position: _offset, child: widget.child);
  }
}

/// Pulse widget
class _Pulse extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final double minScale;
  final double maxScale;
  final Color? color;

  const _Pulse({
    required this.child,
    required this.duration,
    required this.minScale,
    required this.maxScale,
    this.color,
  });

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this)
      ..repeat(reverse: true);
    _scale = Tween<double>(begin: widget.minScale, end: widget.maxScale).animate(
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
      animation: _scale,
      builder: (context, child) => Transform.scale(
        scale: _scale.value,
        child: widget.child,
      ),
    );
  }
}

/// Shimmer widget
class _Shimmer extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Color? baseColor;
  final Color? highlightColor;

  const _Shimmer({
    required this.child,
    required this.duration,
    this.baseColor,
    this.highlightColor,
  });

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _shimmer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this)
      ..repeat();
    _shimmer = Tween<double>(begin: -2.0, end: 2.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = widget.baseColor ?? theme.colorScheme.surfaceContainerHighest;
    final highlight = widget.highlightColor ?? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);

    return AnimatedBuilder(
      animation: _shimmer,
      builder: (context, child) => ShaderMask(
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [base, highlight, base],
          stops: [0.0, 0.5, 1.0],
          transform: GradientRotation(_shimmer.value),
        ).createShader(bounds),
        blendMode: BlendMode.srcATop,
        child: widget.child,
      ),
    );
  }
}

/// Staggered list widget
class _StaggeredList extends StatefulWidget {
  final List<Widget> children;
  final Duration duration;
  final Curve curve;
  final Duration delay;
  final Axis direction;

  const _StaggeredList({
    required this.children,
    required this.duration,
    required this.curve,
    required this.delay,
    required this.direction,
  });

  @override
  State<_StaggeredList> createState() => _StaggeredListState();
}

class _StaggeredListState extends State<_StaggeredList> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);

    _animations = widget.children.asMap().entries.map((entry) {
      final index = entry.key;
      final start = (index * widget.delay.inMilliseconds) / 1000.0;
      final end = start + widget.duration.inMilliseconds / 1000.0;
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Interval(
            start.clamp(0.0, 1.0),
            end.clamp(0.0, 1.0),
            curve: widget.curve,
          ),
        ),
      );
    }).toList();

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.direction == Axis.vertical
        ? Column(
            children: _animations.asMap().entries.map((entry) {
              final index = entry.key;
              final animation = entry.value;
              return AnimatedBuilder(
                animation: animation,
                builder: (context, child) => Opacity(
                  opacity: animation.value,
                  child: Transform.translate(
                    offset: Offset(0, 20 * (1 - animation.value)),
                    child: widget.children[index],
                  ),
                ),
              );
            }).toList(),
          )
        : Row(
            children: _animations.asMap().entries.map((entry) {
              final index = entry.key;
              final animation = entry.value;
              return AnimatedBuilder(
                animation: animation,
                builder: (context, child) => Opacity(
                  opacity: animation.value,
                  child: Transform.translate(
                    offset: Offset(20 * (1 - animation.value), 0),
                    child: widget.children[index],
                  ),
                ),
              );
            }).toList(),
          );
  }
}

/// Extension for easy animation access
extension AnimationExtensions on BuildContext {
  Duration get durationFast => AppDuration.fast;
  Duration get durationNormal => AppDuration.normal;
  Duration get durationSlow => AppDuration.slow;

  Curve get curveStandard => AppCurve.standard;
  Curve get curveEnter => AppCurve.enter;
  Curve get curveExit => AppCurve.exit;
  Curve get curveEmphasize => AppCurve.emphasize;
  Curve get curvePress => AppCurve.press;
}