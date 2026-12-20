// Simple English labels with Hindi, following the language chosen in Setup.

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';

/// A label in English and Hindi.
class Tr {
  const Tr(this.en, this.hi);
  final String en;
  final String hi;

  /// One line of text for places with no room for two lines.
  String of(BuildContext context) =>
      AppScope.of(context).language == AppLanguage.hindi ? hi : en;
}

/// Shows English, Hindi, or English with Hindi underneath.
class BiText extends StatelessWidget {
  const BiText(
    this.text, {
    super.key,
    this.style,
    this.hiStyle,
    this.textAlign,
    this.color,
  });

  final Tr text;
  final TextStyle? style;
  final TextStyle? hiStyle;
  final TextAlign? textAlign;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final lang = AppScope.of(context).language;
    final main = (style ?? DefaultTextStyle.of(context).style).copyWith(
      color: color,
    );
    final cross = switch (textAlign) {
      TextAlign.center => CrossAxisAlignment.center,
      TextAlign.right || TextAlign.end => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.start,
    };
    if (lang == AppLanguage.english) {
      return Text(text.en, style: main, textAlign: textAlign);
    }
    if (lang == AppLanguage.hindi) {
      return Text(text.hi, style: main, textAlign: textAlign);
    }
    final small =
        hiStyle ??
        main.copyWith(
          fontSize: (main.fontSize ?? 16) * 0.78,
          fontWeight: FontWeight.w500,
          color: (color ?? main.color)?.withValues(alpha: 0.75),
          height: 1.1,
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: cross,
      children: [
        Text(text.en, style: main, textAlign: textAlign),
        Text(text.hi, style: small, textAlign: textAlign),
      ],
    );
  }
}

/// All user-facing labels in one place. Plain words; never "fraud" or
/// "cheat" (PRD §11).
class S {
  S._();
  static const appName = Tr('SahiTaul', 'सही तौल');
  static const tagline = Tr(
    'Check the shop scale and your bill',
    'दुकान का तराज़ू और अपना बिल जाँचें',
  );

  // Setup
  static const phoneWeight = Tr('Your phone weight', 'आपके फ़ोन का वज़न');
  static const phoneWeightHelp = Tr(
    'Weigh your phone with its cover on a scale you trust, like a kitchen scale.',
    'फ़ोन को कवर के साथ किसी भरोसेमंद तराज़ू पर तौलें।',
  );
  static const coverReminder = Tr(
    'Weigh again if you change your phone cover.',
    'कवर बदलें तो फ़ोन दोबारा तौलें।',
  );
  static const note = Tr('Note (optional)', 'नोट (ज़रूरी नहीं)');
  static const language = Tr('Language', 'भाषा');
  static const saveAndStart = Tr('Save and start', 'सेव करें');

  // Home
  static const checkBill = Tr('Check bill', 'बिल जाँचें');
  static const checkBillHelp = Tr('Weight × price', 'वज़न × दाम');
  static const checkScale = Tr('Check scale', 'तराज़ू जाँचें');
  static const checkScaleHelp = Tr(
    'Use your phone as a test weight',
    'फ़ोन से तराज़ू जाँचें',
  );
  static const recent = Tr('Recent', 'हाल के');
  static const history = Tr('History', 'इतिहास');
  static const nothingYet = Tr('Nothing saved yet', 'अभी कुछ सेव नहीं');

  // Bill
  static const weight = Tr('Weight', 'वज़न');
  static const pricePerKg = Tr('Price per kg', 'दाम प्रति किलो');
  static const item = Tr('Item (optional)', 'सामान (ज़रूरी नहीं)');
  static const total = Tr('Total', 'कुल');
  static const saveBill = Tr('Save bill', 'बिल सेव करें');
  static const sayPrice = Tr('Say the price', 'दाम बोलें');
  static const tapToEnter = Tr('Tap to type', 'टाइप करें');

  // Scale check
  static const beforeYouStart = Tr('Before you start', 'शुरू करने से पहले');
  static const scaleStep = Tr('Scale step', 'तराज़ू का स्टेप');
  static const scaleStepHelp = Tr(
    'The smallest jump on the display, e.g. 5 g means 0, 5, 10, 15…',
    'डिस्प्ले पर सबसे छोटा बदलाव',
  );
  static const displayShows = Tr('The scale shows', 'तराज़ू दिखाता है');
  static const hygiene = Tr(
    'Use a clean bag and make sure the scale shows 0.',
    'साफ़ थैली रखें और देखें कि तराज़ू 0 दिखाए।',
  );
  static const step1 = Tr('Put only your phone', 'सिर्फ़ फ़ोन रखें');
  static const step2 = Tr('Put only the goods', 'सिर्फ़ सामान रखें');
  static const step3 = Tr(
    'Put goods and phone together',
    'सामान और फ़ोन साथ रखें',
  );
  static const readingShown = Tr('Reading on the scale', 'तराज़ू की रीडिंग');
  static const rateOptional = Tr('Price per kg (optional)', 'दाम प्रति किलो');
  static const next = Tr('Next', 'आगे');
  static const start = Tr('Start', 'शुरू करें');
  static const seeResult = Tr('See result', 'नतीजा देखें');
  static const secondTest = Tr('Second test', 'दूसरी जाँच');
  static const repeatTest = Tr('Repeat test', 'दोबारा जाँचें');
  static const skip = Tr('Skip', 'छोड़ें');

  // Result
  static const save = Tr('Save', 'सेव करें');
  static const saved = Tr('Saved', 'सेव हो गया');
  static const testAgain = Tr('Test again', 'फिर से जाँचें');
  static const done = Tr('Done', 'हो गया');
  static const details = Tr('Details', 'विवरण');

  // History
  static const bills = Tr('Bills', 'बिल');
  static const scaleChecks = Tr('Scale checks', 'तराज़ू जाँच');
  static const totalSpent = Tr('Total spent', 'कुल ख़र्च');

  // Keypad, camera, voice
  static const useCamera = Tr('Read with camera', 'कैमरे से पढ़ें');
  static const typeNumber = Tr('Type', 'टाइप');
  static const speak = Tr('Speak', 'बोलें');
  static const cantRead = Tr(
    "Can't read clearly. Type the number.",
    'साफ़ नहीं पढ़ पाया। नंबर टाइप करें।',
  );
}
