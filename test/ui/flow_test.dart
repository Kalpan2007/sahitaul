// TESTING.md §5 — widget tests with a fake store, voice and digit reader.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/scale_check.dart';
import 'package:sahitaul/voice/voice_input.dart';

import 'helpers.dart';

/// Runs one 3-step scale check with typed readings.
Future<void> scaleCheck(
  WidgetTester tester,
  String a,
  String g,
  String t, {
  bool fromHome = true,
}) async {
  if (fromHome) {
    await tapKey(tester, 'home_check_scale');
    await tapKey(tester, 'scale_next'); // Start
  }
  await enterValue(tester, 'reading_1', a);
  await tapKey(tester, 'scale_next');
  await enterValue(tester, 'reading_2', g);
  await tapKey(tester, 'scale_next');
  await enterValue(tester, 'reading_3', t);
  await tapKey(tester, 'scale_next'); // See result
}

void main() {
  testWidgets('first launch shows Setup', (tester) async {
    await startApp(tester);
    expect(find.text('Your phone weight'), findsWidgets);
    expect(find.byKey(const Key('phone_weight_tile')), findsOneWidget);
  });

  testWidgets('phone weight limits: 50 rejected, 210 saved', (tester) async {
    final store = await startApp(tester);
    await tapKey(tester, 'phone_weight_tile');
    await typeOnKeypad(tester, '50');
    expect(
      find.text('Phone weight must be between 100 g and 400 g.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('keypad_back')));
    await tester.tap(find.byKey(const Key('keypad_back')));
    await tester.pump();
    await typeOnKeypad(tester, '210');
    await tapKey(tester, 'setup_save');
    expect(find.text('Phone: 210 g'), findsOneWidget);
    expect(store.profile!.weightGrams, 210);
  });

  testWidgets('bill by keypad: 1100 g at ₹40 → ₹44.00', (tester) async {
    await startApp(tester, phoneGrams: 210);
    await tapKey(tester, 'home_check_bill');
    await enterValue(tester, 'bill_weight', '1100');
    await enterValue(tester, 'bill_rate', '40');
    expect(find.text('₹44.00'), findsOneWidget);
    expect(find.text('1.100 kg × ₹40/kg'), findsOneWidget);
  });

  testWidgets('bill by fake voice: "paneer 90 rupees pav", 250 g → ₹90.00', (
    tester,
  ) async {
    await startApp(
      tester,
      phoneGrams: 210,
      voice: FakeVoiceInput(['paneer 90 rupees pav']),
    );
    await tapKey(tester, 'home_check_bill');
    await enterValue(tester, 'bill_weight', '250');
    await tapKey(tester, 'mic_rate');
    expect(find.byKey(const Key('voice_text')), findsOneWidget);
    await tapKey(tester, 'voice_use');
    expect(find.text('₹90.00'), findsOneWidget);
    // The heard item fills the form and can be saved.
    expect(find.widgetWithText(TextField, 'paneer'), findsOneWidget);
    await tapKey(tester, 'save_bill');
    expect(find.text('Phone: 210 g'), findsOneWidget, reason: 'back on Home');
  });

  testWidgets('voice text can be edited before it is used', (tester) async {
    await startApp(
      tester,
      phoneGrams: 210,
      voice: FakeVoiceInput(['tomato 40 rupees kilo']),
    );
    await tapKey(tester, 'home_check_bill');
    await enterValue(tester, 'bill_weight', '1000');
    await tapKey(tester, 'mic_rate');
    await tester.enterText(
      find.byKey(const Key('voice_text')),
      'tomato 50 rupees kilo',
    );
    await tester.pump();
    await tapKey(tester, 'voice_use');
    expect(find.text('₹50.00'), findsOneWidget);
  });

  testWidgets('unit assumed: "onion 35" shows "Per kg?"', (tester) async {
    await startApp(
      tester,
      phoneGrams: 210,
      voice: FakeVoiceInput(['onion 35']),
    );
    await tapKey(tester, 'home_check_bill');
    await tapKey(tester, 'mic_rate');
    await tapKey(tester, 'voice_use');
    expect(find.text('Per kg?'), findsOneWidget);
  });

  testWidgets('no speech on this phone → mic hidden, keypad works', (
    tester,
  ) async {
    await startApp(
      tester,
      phoneGrams: 210,
      voice: FakeVoiceInput(['x'], available: false),
    );
    await tapKey(tester, 'home_check_bill');
    expect(find.byKey(const Key('mic_rate')), findsNothing);
    await enterValue(tester, 'bill_rate', '40');
    expect(find.text('₹40/kg'), findsOneWidget);
  });

  testWidgets('scale check green: 210, 1000, 1210 → OK', (tester) async {
    await startApp(tester, phoneGrams: 210);
    await scaleCheck(tester, '210', '1000', '1210');
    expect(find.byKey(const Key('verdict_word')), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
    expect(
      find.text(
        'Your phone added exactly its own weight. This scale looks right.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('scale check by voice fills the reading and enables Next', (
    tester,
  ) async {
    await startApp(
      tester,
      phoneGrams: 210,
      voice: FakeVoiceInput(['do sau das', 'ek hazaar', 'twelve ten']),
    );
    await tapKey(tester, 'home_check_scale');
    await tapKey(tester, 'scale_next');
    for (final step in [1, 2, 3]) {
      await tapKey(tester, 'mic_reading_$step');
      await tapKey(tester, 'voice_use');
      final next = tester.widget<FilledButton>(
        find.descendant(
          of: find.byKey(const Key('scale_next')),
          matching: find.byType(FilledButton),
        ),
      );
      expect(
        next.onPressed,
        isNotNull,
        reason: 'Next enabled after step $step',
      );
      await tapKey(tester, 'scale_next');
    }
    expect(find.text('OK'), findsOneWidget);
  });

  testWidgets('red then confirm: 230/1100/1330 twice → final RED', (
    tester,
  ) async {
    await startApp(tester, phoneGrams: 210);
    await scaleCheck(tester, '230', '1100', '1330');
    expect(find.text(ScaleCheckText.repeatRed), findsOneWidget);
    await tapKey(tester, 'repeat_test');
    await scaleCheck(tester, '230', '1100', '1330', fromHome: false);
    expect(find.text('Scale looks wrong'), findsOneWidget);
    expect(find.text('not confirmed'), findsNothing);
  });

  testWidgets('red then green → final YELLOW, tests did not agree', (
    tester,
  ) async {
    await startApp(tester, phoneGrams: 210);
    await scaleCheck(tester, '230', '1100', '1330');
    await tapKey(tester, 'repeat_test');
    await scaleCheck(tester, '210', '1000', '1210', fromHome: false);
    expect(find.text('Check again'), findsOneWidget);
    expect(find.text('The two tests did not agree.'), findsOneWidget);
  });

  testWidgets('skip second test → RED marked "not confirmed"', (tester) async {
    await startApp(tester, phoneGrams: 210);
    await scaleCheck(tester, '230', '1100', '1330');
    await tapKey(tester, 'skip_second_test');
    expect(find.text('Scale looks wrong'), findsOneWidget);
    expect(find.text('not confirmed'), findsOneWidget);
  });

  testWidgets('mixed-up readings: 210, 1000, 900', (tester) async {
    await startApp(tester, phoneGrams: 210);
    await scaleCheck(tester, '210', '1000', '900');
    expect(
      find.text("These readings don't fit together. Please try again."),
      findsOneWidget,
    );
  });

  testWidgets('no camera in steps 1 and 3', (tester) async {
    await startApp(tester, phoneGrams: 210, reader: MissingModelReader.new);
    await tapKey(tester, 'home_check_scale');
    await tapKey(tester, 'scale_next');
    expect(
      find.byKey(const Key('camera_button')),
      findsNothing,
      reason: 'step 1',
    );
    await enterValue(tester, 'reading_1', '210');
    await tapKey(tester, 'scale_next');
    expect(
      find.byKey(const Key('camera_button')),
      findsOneWidget,
      reason: 'step 2',
    );
    await enterValue(tester, 'reading_2', '1000');
    await tapKey(tester, 'scale_next');
    expect(
      find.byKey(const Key('camera_button')),
      findsNothing,
      reason: 'step 3',
    );
  });

  testWidgets('model missing → message and keypad', (tester) async {
    await startApp(tester, phoneGrams: 210, reader: MissingModelReader.new);
    await tapKey(tester, 'home_check_bill');
    await tapKey(tester, 'camera_button');
    expect(
      find.text('Camera reading is not available on this phone.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('keypad_done')), findsOneWidget);
    await typeOnKeypad(tester, '1100');
    expect(find.text('1,100 g'), findsOneWidget);
  });

  testWidgets('history shows a saved bill and a saved check', (tester) async {
    await startApp(tester, phoneGrams: 210);
    await tapKey(tester, 'home_check_bill');
    await enterValue(tester, 'bill_weight', '1100');
    await enterValue(tester, 'bill_rate', '40');
    await tapKey(tester, 'save_bill');

    await scaleCheck(tester, '210', '1000', '1210');
    await tapKey(tester, 'result_save');
    await tapKey(tester, 'result_done');

    await tapKey(tester, 'open_history');
    expect(find.text('₹44.00'), findsWidgets);
    expect(find.byKey(const Key('total_spent')), findsOneWidget);
    await tapKey(tester, 'tab_checks');
    expect(find.text('OK'), findsOneWidget);
  });

  testWidgets('no banned words on any screen', (tester) async {
    final seen = <String>[];
    void collect() => seen.addAll(allText(tester));

    await startApp(tester, voice: FakeVoiceInput(['onion 35']));
    collect();
    await tapKey(tester, 'phone_weight_tile');
    collect();
    await typeOnKeypad(tester, '210');
    await tapKey(tester, 'setup_save');
    collect();
    await tapKey(tester, 'home_check_bill');
    collect();
    await tapKey(tester, 'mic_rate');
    collect();
    await tapKey(tester, 'voice_use');
    collect();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await scaleCheck(tester, '230', '1100', '1330');
    collect();
    await tapKey(tester, 'skip_second_test');
    collect();
    await tapKey(tester, 'result_save');
    await tapKey(tester, 'result_done');
    await tapKey(tester, 'open_history');
    collect();
    await tapKey(tester, 'tab_checks');
    collect();

    expect(seen, isNotEmpty);
    for (final text in seen) {
      final lower = text.toLowerCase();
      expect(lower.contains('fraud'), isFalse, reason: text);
      expect(lower.contains('cheat'), isFalse, reason: text);
      expect(lower.contains('dishonest'), isFalse, reason: text);
    }
  });
}
