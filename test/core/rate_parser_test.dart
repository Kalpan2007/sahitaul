// Testing.md §3.4. Golden cases come from test/fixtures/rate_parser_cases.json;
// the inline cases come from PRD §5.2 and Testing.md §5 / §7.2.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/rate_parser.dart';

import 'fixture_utils.dart';

const fixturePath = 'test/fixtures/rate_parser_cases.json';

void expectRate(
  String text, {
  required String? item,
  double? rate,
  bool unitAssumed = false,
  RateParseError? error,
}) {
  final r = RateParser.parse(text);
  expect(r.error, error, reason: 'error for "$text"');
  expect(r.item, item, reason: 'item for "$text"');
  if (rate == null) {
    expect(r.ratePerKg, isNull, reason: 'rate for "$text"');
  } else {
    expect(r.ratePerKg, closeTo(rate, 0.001), reason: 'rate for "$text"');
  }
  expect(r.unitAssumed, unitAssumed, reason: 'unitAssumed for "$text"');
}

void main() {
  group('manual test phrases (Testing.md §7.2)', () {
    test('Tomato 40 rupees kilo', () {
      expectRate('Tomato 40 rupees kilo', item: 'tomato', rate: 40);
    });
    test('Aloo tees rupaye kilo', () {
      expectRate('Aloo tees rupaye kilo', item: 'aloo', rate: 30);
    });
    test('Paneer 90 rupees pav', () {
      expectRate('Paneer 90 rupees pav', item: 'paneer', rate: 360);
    });
    test('250 gram ka 30 rupaya', () {
      expectRate('250 gram ka 30 rupaya', item: null, rate: 120);
    });
  });

  group('units', () {
    test('no unit → 1 kg assumed', () {
      expectRate('onion 35', item: 'onion', rate: 35, unitAssumed: true);
    });
    test('kg, kilogram, किलो', () {
      expectRate('dal 120 rs kg', item: 'dal', rate: 120);
      expectRate('rice 60 rupees per kilogram', item: 'rice', rate: 60);
      expectRate('टमाटर 40 रुपये किलो', item: 'टमाटर', rate: 40);
    });
    test('aadha kilo / आधा किलो / 500 g', () {
      expectRate('bhindi 30 rupees aadha kilo', item: 'bhindi', rate: 60);
      expectRate('bhindi 30 rupees adha kilo', item: 'bhindi', rate: 60);
      expectRate('भिंडी 30 रुपये आधा किलो', item: 'भिंडी', rate: 60);
      expectRate('bhindi 30 rupees 500 gram', item: 'bhindi', rate: 60);
      expectRate('bhindi 30 rupees 500 g', item: 'bhindi', rate: 60);
    });
    test('pav / paav / pao / पाव / 250 g', () {
      for (final w in ['pav', 'paav', 'pao', 'पाव', '250 gram', '250g']) {
        expectRate('mirch 20 rupees $w', item: 'mirch', rate: 80);
      }
    });
    test('100 g and any <n> gram', () {
      expectRate('kaju 100 rupees 100 g', item: 'kaju', rate: 1000);
      expectRate('elaichi 50 rs 20 gram', item: 'elaichi', rate: 2500);
    });
  });

  group('price', () {
    test('number next to a currency word wins over other numbers', () {
      expectRate('₹40 per kg tomato', item: null, rate: 40);
      expectRate('rs 40 kilo', item: null, rate: 40);
      expectRate('Rs. 45/kg', item: null, rate: 45);
      expectRate('apple 2 kilo 150 rupees kilo', item: 'apple', rate: 150);
    });
    test('no currency word → last number that is not part of a unit', () {
      expectRate('tomato 40 kilo', item: 'tomato', rate: 40);
      expectRate('kaju 100 g 90', item: 'kaju', rate: 900);
    });
    test('number words in Hindi and Devanagari', () {
      expectRate('gobhi chalis rupaye kilo', item: 'gobhi', rate: 40);
      expectRate('गोभी चालीस रुपये किलो', item: 'गोभी', rate: 40);
      expectRate('kaju dedh sau rupaye pav', item: 'kaju', rate: 600);
      expectRate('ghee do sau rupaye aadha kilo', item: 'ghee', rate: 400);
      expectRate('mango eighty rupees kilo', item: 'mango', rate: 80);
    });
  });

  group('item', () {
    test('words before the first number, lower-cased', () {
      expectRate('Green Chilli 80 rupees kilo', item: 'green chilli', rate: 80);
      expectRate('Lauki 30', item: 'lauki', rate: 30, unitAssumed: true);
    });
    test('trailing filler words are dropped', () {
      expectRate('tamatar ka bhav 40 rupay kilo', item: 'tamatar', rate: 40);
    });
    test('no words before the number → null', () {
      expectRate('40 rupees kilo', item: null, rate: 40);
    });
  });

  group('errors', () {
    test('empty text → EMPTY_INPUT', () {
      expectRate('', item: null, error: RateParseError.emptyInput);
      expectRate('   ', item: null, error: RateParseError.emptyInput);
    });
    test('no price → NO_PRICE_FOUND', () {
      expectRate('tomato kilo', item: null, error: RateParseError.noPriceFound);
      expectRate('tomato', item: null, error: RateParseError.noPriceFound);
    });
  });

  group('golden rate parser cases', () {
    final file = File(fixturePath);
    if (!file.existsSync()) {
      test(
        'rate_parser_cases.json',
        () {},
        skip: '$fixturePath is missing (AUDIT.md E4)',
      );
      return;
    }
    final cases = fixtureCases(jsonDecode(file.readAsStringSync()));
    for (final (i, c) in cases.indexed) {
      final text = (valueAt(c, ['input', 'text']) ?? '').toString();
      test('"$text" (${c['name'] ?? i})', () {
        final expected = c.containsKey('expected') ? asMap(c['expected']) : c;
        final r = RateParser.parse(text);
        expect(r.error?.code, valueAt(expected, ['error']), reason: 'error');
        expect(r.item, valueAt(expected, ['item']), reason: 'item');
        expectClose(
          r.ratePerKg,
          valueAt(expected, ['ratePerKg', 'rate_per_kg']),
          0.001,
          'ratePerKg',
        );
        final ua = valueAt(expected, ['unitAssumed', 'unit_assumed']);
        if (ua != null) expect(r.unitAssumed, ua, reason: 'unitAssumed');
      });
    }
  });

  group('spoken readings for the scale check (PRD §7)', () {
    const cases = <String, double?>{
      'two thirty': 230,
      'do sau tees': 230,
      'दो सौ तीस': 230,
      '230': 230,
      '230 grams': 230,
      'two hundred and ten grams': 210,
      'twelve fifty': 1250,
      '1.100 kilo': 1100,
      '1.1 kg': 1100,
      'ek hazaar do sau': 1200,
      'dedh kilo': 1500,
      'aadha kilo': 500,
      'nothing here': null,
      '': null,
    };
    cases.forEach((text, grams) {
      test('"$text" → $grams', () {
        expect(parseSpokenReading(text), grams);
      });
    });
  });
}
