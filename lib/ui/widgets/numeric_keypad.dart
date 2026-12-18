import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_animations.dart';

/// Ultra-fast custom numeric keypad component
/// 3x4 grid (1-9, 0, backspace, confirm)
/// Haptic feedback, large keys (60x60dp min), decimal support
/// Dark/light adaptive, press animation (scale 0.95)

typedef OnNumberChanged = void Function(String value);
typedef OnConfirm = void Function(double value);
typedef OnBackspace = void Function();

class NumericKeypad extends StatefulWidget {
  final String initialValue;
  final OnNumberChanged onNumberChanged;
  final OnConfirm onConfirm;
  final OnBackspace? onBackspace;
  final bool allowDecimal;
  final int maxDecimalPlaces;
  final int maxIntegerDigits;
  final String? label;
  final String? hint;
  final TextInputAction textInputAction;
  final bool autoFocus;
  final Color? primaryColor;
  final Color? backgroundColor;
  final double keySize;
  final double keyGap;

  const NumericKeypad({
    super.key,
    this.initialValue = '',
    required this.onNumberChanged,
    required this.onConfirm,
    this.onBackspace,
    this.allowDecimal = true,
    this.maxDecimalPlaces = 2,
    this.maxIntegerDigits = 8,
    this.label,
    this.hint,
    this.textInputAction = TextInputAction.done,
    this.autoFocus = false,
    this.primaryColor,
    this.backgroundColor,
    this.keySize = 64.0,
    this.keyGap = 8.0,
  });

  @override
  State<NumericKeypad> createState() => _NumericKeypadState();
}

class _NumericKeypadState extends State<NumericKeypad> with TickerProviderStateMixin {
  late String _value;
  late List<AnimationController> _keyControllers;
  late List<Animation<double>> _keyScales;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;

    // Create animation controllers for each key (12 keys: 0-9, backspace, confirm)
    _keyControllers = List.generate(12, (index) {
      return AnimationController(
        duration: AppDuration.keypadPress,
        vsync: this,
      );
    });

    _keyScales = _keyControllers.map((controller) {
      return Tween<double>(begin: 1.0, end: 0.95).animate(
        CurvedAnimation(parent: controller, curve: AppCurve.keypad),
      );
    }).toList();
  }

  @override
  void dispose() {
    for (final controller in _keyControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onKeyTap(int keyIndex, String digit) {
    _triggerHaptic();
    _animateKey(keyIndex);
    _addDigit(digit);
  }

  void _onBackspaceTap(int keyIndex) {
    _triggerHaptic();
    _animateKey(keyIndex);
    _removeDigit();
  }

  void _onConfirmTap(int keyIndex) {
    _triggerHaptic();
    _animateKey(keyIndex);
    _confirm();
  }

  void _triggerHaptic() {
    HapticFeedback.lightImpact();
  }

  void _animateKey(int keyIndex) {
    final controller = _keyControllers[keyIndex];
    controller.forward().then((_) => controller.reverse());
  }

  void _addDigit(String digit) {
    setState(() {
      if (digit == '.') {
        if (!widget.allowDecimal) return;
        if (_value.contains('.')) return;
        if (_value.isEmpty) {
          _value = '0.';
        } else {
          _value += '.';
        }
      } else {
        // Check integer digit limit
        final parts = _value.split('.');
        if (parts[0].length >= widget.maxIntegerDigits) return;

        // Check decimal places limit
        if (parts.length > 1 && parts[1].length >= widget.maxDecimalPlaces) return;

        if (_value == '0' || _value == '0.') {
          _value = digit + (_value.contains('.') ? '.' : '');
        } else {
          _value += digit;
        }
      }
      widget.onNumberChanged(_value);
    });
  }

  void _removeDigit() {
    setState(() {
      if (_value.isNotEmpty) {
        _value = _value.substring(0, _value.length - 1);
        if (_value == '-') _value = '';
        widget.onNumberChanged(_value);
        widget.onBackspace?.call();
      }
    });
  }

  void _confirm() {
    final value = double.tryParse(_value) ?? 0.0;
    widget.onConfirm(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = widget.primaryColor ?? colorScheme.primary;
    final backgroundColor = widget.backgroundColor ?? colorScheme.surface;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Display area
        if (widget.label != null || widget.hint != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(AppRadius.input),
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (widget.label != null) ...[
                  Text(
                    widget.label!,
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                Text(
                  _value.isEmpty ? (widget.hint ?? '0') : _value,
                  style: theme.textTheme.displaySmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Inter',
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: _value.isEmpty
                        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
                        : colorScheme.onSurface,
                  ),
                  textAlign: TextAlign.end,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // Keypad grid
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.3),
              width: 0.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: 1, 2, 3
              _buildKeyRow([
                _KeypadKeyData('1', '1', 0, onTap: (idx) => _onKeyTap(idx, '1')),
                _KeypadKeyData('2', '2', 1, onTap: (idx) => _onKeyTap(idx, '2')),
                _KeypadKeyData('3', '3', 2, onTap: (idx) => _onKeyTap(idx, '3')),
              ], primaryColor, colorScheme),

              const SizedBox(height: 8),

              // Row 2: 4, 5, 6
              _buildKeyRow([
                _KeypadKeyData('4', '4', 3, onTap: (idx) => _onKeyTap(idx, '4')),
                _KeypadKeyData('5', '5', 4, onTap: (idx) => _onKeyTap(idx, '5')),
                _KeypadKeyData('6', '6', 5, onTap: (idx) => _onKeyTap(idx, '6')),
              ], primaryColor, colorScheme),

              const SizedBox(height: 8),

              // Row 3: 7, 8, 9
              _buildKeyRow([
                _KeypadKeyData('7', '7', 6, onTap: (idx) => _onKeyTap(idx, '7')),
                _KeypadKeyData('8', '8', 7, onTap: (idx) => _onKeyTap(idx, '8')),
                _KeypadKeyData('9', '9', 8, onTap: (idx) => _onKeyTap(idx, '9')),
              ], primaryColor, colorScheme),

              const SizedBox(height: 8),

              // Row 4: ., 0, backspace
              _buildKeyRow([
                _KeypadKeyData(
                  widget.allowDecimal ? '.' : '',
                  '.',
                  9,
                  enabled: widget.allowDecimal,
                  icon: widget.allowDecimal ? null : Icons.lock_outline_rounded,
                  onTap: (idx) => _onKeyTap(idx, '.'),
                ),
                _KeypadKeyData('0', '0', 10, onTap: (idx) => _onKeyTap(idx, '0')),
                _KeypadKeyData(
                  '',
                  'backspace',
                  11,
                  icon: Icons.backspace_outlined,
                  isAction: true,
                  onTap: _onBackspaceTap,
                ),
              ], primaryColor, colorScheme),

              const SizedBox(height: 8),

              // Row 5: Confirm (full width)
              _buildConfirmKey(primaryColor, colorScheme),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKeyRow(
    List<_KeypadKeyData> keys,
    Color primaryColor,
    ColorScheme colorScheme,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: keys.map((keyData) {
        final index = keyData.animationIndex;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: widget.keyGap / 2),
            child: _AnimatedKeypadKey(
              keyData: keyData,
              animation: _keyScales[index],
              primaryColor: primaryColor,
              colorScheme: colorScheme,
              keySize: widget.keySize,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildConfirmKey(Color primaryColor, ColorScheme colorScheme) {
    return _AnimatedKeypadKey(
      keyData: _KeypadKeyData(
        'CONFIRM',
        'confirm',
        11, // Reuse last animation
        isAction: true,
        isPrimary: true,
        onTap: _onConfirmTap,
      ),
      animation: _keyScales[11],
      primaryColor: primaryColor,
      colorScheme: colorScheme,
      keySize: widget.keySize,
      isFullWidth: true,
    );
  }
}

class _KeypadKeyData {
  final String label;
  final String value;
  final int animationIndex;
  final bool enabled;
  final IconData? icon;
  final bool isAction;
  final bool isPrimary;
  final void Function(int)? onTap;

  const _KeypadKeyData(
    this.label,
    this.value,
    this.animationIndex, {
    this.enabled = true,
    this.icon,
    this.isAction = false,
    this.isPrimary = false,
    this.onTap,
  });
}

class _AnimatedKeypadKey extends StatelessWidget {
  final _KeypadKeyData keyData;
  final Animation<double> animation;
  final Color primaryColor;
  final ColorScheme colorScheme;
  final double keySize;
  final bool isFullWidth;

  const _AnimatedKeypadKey({
    required this.keyData,
    required this.animation,
    required this.primaryColor,
    required this.colorScheme,
    required this.keySize,
    this.isFullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Transform.scale(
        scale: animation.value,
        child: child,
      ),
      child: _KeypadKey(
        keyData: keyData,
        primaryColor: primaryColor,
        colorScheme: colorScheme,
        keySize: keySize,
        isFullWidth: isFullWidth,
      ),
    );
  }
}

class _KeypadKey extends StatelessWidget {
  final _KeypadKeyData keyData;
  final Color primaryColor;
  final ColorScheme colorScheme;
  final double keySize;
  final bool isFullWidth;

  const _KeypadKey({
    required this.keyData,
    required this.primaryColor,
    required this.colorScheme,
    required this.keySize,
    this.isFullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Determine colors based on key type
    Color backgroundColor;
    Color foregroundColor;
    Color borderColor;

    if (keyData.isPrimary) {
      backgroundColor = primaryColor;
      foregroundColor = colorScheme.onPrimary;
      borderColor = Colors.transparent;
    } else if (keyData.isAction) {
      backgroundColor = colorScheme.surfaceContainerHighest;
      foregroundColor = colorScheme.onSurface;
      borderColor = colorScheme.outlineVariant;
    } else {
      backgroundColor = colorScheme.surface;
      foregroundColor = colorScheme.onSurface;
      borderColor = colorScheme.outlineVariant.withValues(alpha: 0.5);
    }

    // Disabled state
    if (!keyData.enabled) {
      backgroundColor = colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
      foregroundColor = colorScheme.onSurfaceVariant.withValues(alpha: 0.4);
      borderColor = colorScheme.outlineVariant.withValues(alpha: 0.3);
    }

    return Semantics(
      label: keyData.label.isEmpty ? keyData.value : keyData.label,
      button: true,
      enabled: keyData.enabled,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: keyData.enabled
              ? () {
                  if (keyData.onTap != null) {
                    keyData.onTap!(keyData.animationIndex);
                  }
                }
              : null,
          borderRadius: BorderRadius.circular(AppRadius.button),
          splashColor: keyData.isPrimary
              ? colorScheme.onPrimary.withValues(alpha: 0.1)
              : primaryColor.withValues(alpha: 0.1),
          highlightColor: keyData.isPrimary
              ? colorScheme.onPrimary.withValues(alpha: 0.05)
              : primaryColor.withValues(alpha: 0.05),
          child: Container(
            width: isFullWidth ? double.infinity : keySize,
            height: keySize,
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: borderColor, width: 1),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.shadow.withValues(alpha: 0.05),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Center(
              child: keyData.icon != null
                  ? Icon(
                      keyData.icon!,
                      size: keySize * 0.4,
                      color: foregroundColor,
                    )
                  : Text(
                      keyData.label,
                      style: theme.textTheme.headlineSmall!.copyWith(
                        fontWeight: keyData.isPrimary ? FontWeight.w600 : FontWeight.w500,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: foregroundColor,
                        fontSize: keyData.isPrimary ? 16 : keySize * 0.35,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Numeric keypad as a bottom sheet
class NumericKeypadBottomSheet extends StatelessWidget {
  final String initialValue;
  final OnNumberChanged onNumberChanged;
  final OnConfirm onConfirm;
  final OnBackspace? onBackspace;
  final bool allowDecimal;
  final int maxDecimalPlaces;
  final int maxIntegerDigits;
  final String? label;
  final String? hint;
  final String title;
  final String confirmLabel;

  const NumericKeypadBottomSheet({
    super.key,
    this.initialValue = '',
    required this.onNumberChanged,
    required this.onConfirm,
    this.onBackspace,
    this.allowDecimal = true,
    this.maxDecimalPlaces = 2,
    this.maxIntegerDigits = 8,
    this.label,
    this.hint,
    this.title = 'Enter Amount',
    this.confirmLabel = 'Confirm',
  });

  static Future<double?> show(
    BuildContext context, {
    String initialValue = '',
    required OnNumberChanged onNumberChanged,
    required OnConfirm onConfirm,
    OnBackspace? onBackspace,
    bool allowDecimal = true,
    int maxDecimalPlaces = 2,
    int maxIntegerDigits = 8,
    String? label,
    String? hint,
    String title = 'Enter Amount',
    String confirmLabel = 'Confirm',
  }) {
    return showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => NumericKeypadBottomSheet(
        initialValue: initialValue,
        onNumberChanged: onNumberChanged,
        onConfirm: onConfirm,
        onBackspace: onBackspace,
        allowDecimal: allowDecimal,
        maxDecimalPlaces: maxDecimalPlaces,
        maxIntegerDigits: maxIntegerDigits,
        label: label,
        hint: hint,
        title: title,
        confirmLabel: confirmLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.bottomSheet),
          ),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: theme.textTheme.headlineSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // Keypad
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: NumericKeypad(
              initialValue: initialValue,
              onNumberChanged: onNumberChanged,
              onConfirm: (value) {
                onConfirm(value);
                Navigator.pop(context, value);
              },
              onBackspace: onBackspace,
              allowDecimal: allowDecimal,
              maxDecimalPlaces: maxDecimalPlaces,
              maxIntegerDigits: maxIntegerDigits,
              label: label,
              hint: hint,
            ),
          ),

              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}

/// Inline numeric keypad for forms
class InlineNumericKeypad extends StatelessWidget {
  final TextEditingController controller;
  final String? label;
  final String? hint;
  final bool allowDecimal;
  final int maxDecimalPlaces;
  final int maxIntegerDigits;
  final String? Function(String?)? validator;
  final void Function(double)? onSubmitted;

  const InlineNumericKeypad({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.allowDecimal = true,
    this.maxDecimalPlaces = 2,
    this.maxIntegerDigits = 8,
    this.validator,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        TextFormField(
          controller: controller,
          readOnly: true,
          showCursor: false,
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: const Icon(Icons.keyboard_rounded),
          ),
          validator: validator != null
              ? (value) => validator!(value)
              : null,
          onTap: () => _showKeypad(context),
        ),
      ],
    );
  }

  void _showKeypad(BuildContext context) {
    NumericKeypadBottomSheet.show(
      context,
      initialValue: controller.text,
      label: label,
      hint: hint,
      allowDecimal: allowDecimal,
      maxDecimalPlaces: maxDecimalPlaces,
      maxIntegerDigits: maxIntegerDigits,
      onNumberChanged: (value) => controller.text = value,
      onConfirm: (value) {
        controller.text = value.toString();
        onSubmitted?.call(value);
      },
    );
  }
}