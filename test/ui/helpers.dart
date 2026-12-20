import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/app.dart';
import 'package:sahitaul/app_state.dart';
import 'package:sahitaul/data/app_store.dart';
import 'package:sahitaul/data/models.dart';
import 'package:sahitaul/map/map_sync.dart';
import 'package:sahitaul/platform/share_and_pay.dart';
import 'package:sahitaul/vision/digit_reader.dart';
import 'package:sahitaul/voice/voice_input.dart';

/// Starts the app with fakes. Pass [phoneGrams] to skip Setup.
Future<MemoryStore> startApp(
  WidgetTester tester, {
  int? phoneGrams,
  VoiceInput? voice,
  DigitReaderFactory? reader,
  AppLanguage language = AppLanguage.english,
  TrustMapServices? trustMap,
  ShareAndPay? shareAndPay,
  MemoryStore? store,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  store ??= MemoryStore();
  store.settings['language'] = language.code;
  if (phoneGrams != null) await store.saveProfile(phoneGrams, null);
  await tester.pumpWidget(
    SahiTaulApp(
      services: AppServices(
        store: store,
        voice: voice,
        digitReaderFactory: reader,
        trustMap: trustMap,
        shareAndPay: shareAndPay ?? const PlatformShareAndPay(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Types [digits] on the open keypad and presses Done.
Future<void> typeOnKeypad(WidgetTester tester, String digits) async {
  for (final ch in digits.split('')) {
    await tester.tap(find.byKey(Key(ch == '.' ? 'keypad_dot' : 'keypad_$ch')));
    await tester.pump();
  }
  await tester.tap(find.byKey(const Key('keypad_done')));
  await tester.pumpAndSettle();
}

/// Taps a value tile and types a number into the keypad.
Future<void> enterValue(
  WidgetTester tester,
  String tileKey,
  String digits,
) async {
  await tapKey(tester, tileKey);
  await typeOnKeypad(tester, digits);
}

/// Runs one scale check with the keypad (TESTING.md §5).
Future<void> runScaleCheck(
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

/// Every piece of text currently on screen.
List<String> allText(WidgetTester tester) {
  final out = <String>[];
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    out.add(w.data ?? w.textSpan?.toPlainText() ?? '');
  }
  for (final e in find.byType(RichText).evaluate()) {
    out.add((e.widget as RichText).text.toPlainText());
  }
  return out;
}

/// A digit reader whose model is missing.
class MissingModelReader implements DigitReader {
  @override
  Future<void> load() async =>
      throw const DigitReaderUnavailable('model file not found');

  @override
  Future<FrameReading> read(GrayImage crop) => throw UnimplementedError();

  @override
  Future<void> dispose() async {}
}
