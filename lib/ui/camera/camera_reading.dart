import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../vision/digit_reader.dart';
import '../i18n.dart';
import '../widgets/keypad.dart';

/// Reads a weight from the scale display with the camera.
/// Returns grams, or null if the user closed it. If the model cannot load,
/// says so and opens the keypad instead (PRD §6.4).
Future<double?> readWeightWithCamera(BuildContext context) async {
  final state = AppScope.read(context);
  final factory = state.services.digitReaderFactory;
  if (factory == null) return _keypad(context);

  final reader = factory();
  try {
    await reader.load();
  } on DigitReaderUnavailable {
    await reader.dispose();
    if (!context.mounted) return null;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(DigitReaderUnavailable.userMessage)),
    );
    return _keypad(context);
  }
  await reader.dispose();
  if (!context.mounted) return null;
  return _keypad(context);
}

Future<double?> _keypad(BuildContext context) {
  final state = AppScope.read(context);
  return showKeypad(
    context,
    title: S.readingShown,
    weightUnits: true,
    initialUnit: state.displayUnit,
    validate: (v) => v <= 0 ? 'Enter the number shown on the scale.' : null,
  );
}
