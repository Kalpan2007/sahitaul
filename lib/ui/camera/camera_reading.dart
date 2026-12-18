import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/models.dart';
import '../../vision/digit_reader.dart';
import '../../vision/isolate_reader.dart';
import '../i18n.dart';
import '../widgets/keypad.dart';
import 'camera_screen.dart';

/// Reads a weight from the scale display with the camera. Returns grams,
/// or null if the user closed it. The keypad is always the way out:
/// if the reader cannot start, the camera fails, or nothing is read
/// clearly in time, the keypad opens (PRD §6.2.5, §6.4).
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
    _say(context, DigitReaderUnavailable.userMessage);
    return _keypad(context);
  }
  if (!context.mounted || reader is! IsolateDigitReader) {
    await reader.dispose();
    if (!context.mounted) return null;
    return _keypad(context);
  }

  final outcome = await Navigator.of(context).push<CameraOutcome>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => CameraReadingScreen(
        reader: reader,
        kgDisplay: state.displayUnit == DisplayUnit.kilograms,
        onUnitChanged: (kg) => state.setDisplayUnit(
          kg ? DisplayUnit.kilograms : DisplayUnit.grams,
        ),
      ),
    ),
  );
  await reader.dispose();
  if (!context.mounted || outcome == null) return null;
  if (!outcome.edit) return outcome.grams;
  if (outcome.message != null) _say(context, outcome.message!);
  return _keypad(context, initial: outcome.grams);
}

void _say(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<double?> _keypad(BuildContext context, {double? initial}) {
  final state = AppScope.read(context);
  return showKeypad(
    context,
    title: S.readingShown,
    initial: initial,
    weightUnits: true,
    initialUnit: state.displayUnit,
    validate: (v) => v <= 0 ? 'Enter the number shown on the scale.' : null,
  );
}
