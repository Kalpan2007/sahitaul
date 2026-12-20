// Large numeric keypad in a bottom sheet. Every number field in the app can
// be filled with it (PRD §9, CLAUDE.md §4.2).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models.dart';
import '../i18n.dart';
import '../theme.dart';

/// Opens the keypad and returns the number typed, or null if closed.
///
/// With [weightUnits] the user can switch between g and kg; the result is
/// always in grams.
Future<double?> showKeypad(
  BuildContext context, {
  required Tr title,
  String suffix = '',
  double? initial,
  bool allowDecimal = true,
  int maxDecimals = 2,
  int maxIntegerDigits = 6,
  String? Function(double value)? validate,
  bool weightUnits = false,
  DisplayUnit initialUnit = DisplayUnit.grams,
  Tr? helper,
}) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _KeypadSheet(
      title: title,
      suffix: suffix,
      initial: initial,
      allowDecimal: allowDecimal,
      maxDecimals: maxDecimals,
      maxIntegerDigits: maxIntegerDigits,
      validate: validate,
      weightUnits: weightUnits,
      initialUnit: initialUnit,
      helper: helper,
    ),
  );
}

class _KeypadSheet extends StatefulWidget {
  const _KeypadSheet({
    required this.title,
    required this.suffix,
    required this.initial,
    required this.allowDecimal,
    required this.maxDecimals,
    required this.maxIntegerDigits,
    required this.validate,
    required this.weightUnits,
    required this.initialUnit,
    required this.helper,
  });

  final Tr title;
  final String suffix;
  final double? initial;
  final bool allowDecimal;
  final int maxDecimals;
  final int maxIntegerDigits;
  final String? Function(double)? validate;
  final bool weightUnits;
  final DisplayUnit initialUnit;
  final Tr? helper;

  @override
  State<_KeypadSheet> createState() => _KeypadSheetState();
}

class _KeypadSheetState extends State<_KeypadSheet> {
  late DisplayUnit _unit = widget.initialUnit;
  String _text = '';
  String? _error;

  bool get _kg => widget.weightUnits && _unit == DisplayUnit.kilograms;
  bool get _decimalAllowed => widget.allowDecimal || _kg;
  int get _maxDecimals => _kg ? 3 : widget.maxDecimals;

  @override
  void initState() {
    super.initState();
    final v = widget.initial;
    if (v != null && v > 0) _text = _format(_kg ? v / 1000 : v);
  }

  String _format(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    var s = v.toStringAsFixed(_maxDecimals);
    while (s.contains('.') && (s.endsWith('0') || s.endsWith('.'))) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  void _press(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      _error = null;
      if (key == 'back') {
        if (_text.isNotEmpty) _text = _text.substring(0, _text.length - 1);
        return;
      }
      if (key == '.') {
        if (!_decimalAllowed || _text.contains('.')) return;
        _text = _text.isEmpty ? '0.' : '$_text.';
        return;
      }
      final parts = _text.split('.');
      if (parts.length == 2) {
        if (parts[1].length >= _maxDecimals) return;
      } else {
        if (_text == '0') _text = '';
        if (_text.length >= widget.maxIntegerDigits) return;
      }
      _text += key;
    });
  }

  void _setUnit(DisplayUnit u) {
    setState(() {
      final current = double.tryParse(_text);
      if (current != null) {
        final grams = _kg ? current * 1000 : current;
        _unit = u;
        _text = _format(_kg ? grams / 1000 : grams);
      } else {
        _unit = u;
      }
      _error = null;
    });
  }

  void _done() {
    final v = double.tryParse(_text);
    if (v == null) return;
    final value = _kg ? v * 1000 : v;
    final error = widget.validate?.call(value);
    if (error != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suffix = widget.weightUnits ? (_kg ? 'kg' : 'g') : widget.suffix;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 12),
          BiText(widget.title, style: theme.textTheme.titleLarge),
          if (widget.helper != null) ...[
            const SizedBox(height: 4),
            BiText(
              widget.helper!,
              style: theme.textTheme.bodySmall,
              color: AppColors.inkMuted,
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSpace.radius),
              border: Border.all(
                color: _error != null ? AppColors.tomato : AppColors.line,
                width: _error != null ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _text.isEmpty ? '0' : _text,
                      key: const Key('keypad_display'),
                      style: bigNumberStyle.copyWith(
                        color: _text.isEmpty
                            ? AppColors.inkMuted.withValues(alpha: 0.4)
                            : AppColors.ink,
                      ),
                    ),
                  ),
                ),
                if (suffix.isNotEmpty)
                  Text(
                    suffix,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.error_outline, color: AppColors.tomato),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _error!,
                    key: const Key('keypad_error'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.tomato,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (widget.weightUnits) ...[
            const SizedBox(height: 12),
            SegmentedButton<DisplayUnit>(
              segments: const [
                ButtonSegment(
                  value: DisplayUnit.grams,
                  label: Text('g  (1100)'),
                ),
                ButtonSegment(
                  value: DisplayUnit.kilograms,
                  label: Text('kg  (1.100)'),
                ),
              ],
              selected: {_unit},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _setUnit(s.first),
            ),
          ],
          const SizedBox(height: 12),
          _grid(),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('keypad_done'),
            onPressed: _text.isEmpty || _text == '0.' ? null : _done,
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _grid() {
    const keys = [
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      '.',
      '0',
      'back',
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 2.1,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final k in keys)
          if (k == '.' && !_decimalAllowed)
            const SizedBox.shrink()
          else
            _Key(
              key: Key(
                k == '.'
                    ? 'keypad_dot'
                    : k == 'back'
                    ? 'keypad_back'
                    : 'keypad_$k',
              ),
              label: k,
              onTap: () => _press(k),
            ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBack = label == 'back';
    return Material(
      color: isBack ? AppColors.creamDark : Colors.white,
      borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        onTap: onTap,
        child: Center(
          child: isBack
              ? const Icon(
                  Icons.backspace_outlined,
                  size: 28,
                  semanticLabel: 'Delete',
                )
              : Text(
                  label,
                  style: const TextStyle(
                    fontFamily: numberFont,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}
