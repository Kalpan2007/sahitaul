import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/hindi_numbers.dart';

void main() {
  group('HindiNumbers.parse — Testing.md §3.4 table', () {
    const cases = <String, double?>{
      'tees': 30,
      'तीस': 30,
      'pachas': 50,
      'पचास': 50,
      'sau': 100,
      'सौ': 100,
      'do sau': 200,
      'dedh sau': 150,
      'dhai sau': 250,
      'eighty': 80,
      '80': 80,
      'blah': null,
    };
    cases.forEach((input, expected) {
      test('"$input" → $expected', () {
        expect(HindiNumbers.parse(input), expected);
      });
    });
  });

  group('every number 1–100', () {
    test('Latin-script Hindi: every spelling of every number', () {
      for (var n = 1; n <= 99; n++) {
        final spellings = HindiNumbers.hindiLatin[n];
        expect(spellings, isNotNull, reason: 'no Latin spelling for $n');
        for (final word in spellings!) {
          expect(HindiNumbers.parse(word), n, reason: '"$word" should be $n');
        }
      }
      expect(HindiNumbers.parse('sau'), 100);
      expect(HindiNumbers.parse('ek sau'), 100);
    });

    test('Devanagari: every spelling of every number', () {
      for (var n = 1; n <= 99; n++) {
        final spellings = HindiNumbers.hindiDevanagari[n];
        expect(spellings, isNotNull, reason: 'no Devanagari spelling for $n');
        for (final word in spellings!) {
          expect(HindiNumbers.parse(word), n, reason: '"$word" should be $n');
        }
      }
      expect(HindiNumbers.parse('सौ'), 100);
      expect(HindiNumbers.parse('एक सौ'), 100);
    });

    test('Devanagari digits', () {
      expect(HindiNumbers.parse('४०'), 40);
      expect(HindiNumbers.parse('१००'), 100);
    });
  });

  group('compounds', () {
    const cases = <String, double?>{
      'do sau tees': 230,
      'दो सौ तीस': 230,
      'ek sau bees': 120,
      'teen sau': 300,
      'dedh hazaar': 1500,
      'ek hazaar do sau': 1200,
      'two hundred thirty': 230,
      'twenty five': 25,
      'twenty-five': 25,
      'one thousand one hundred': 1100,
      '1,100': 1100,
      '1.5': 1.5,
      'dedh': null, // only valid before sau / hazaar
      'tees blah': null,
    };
    cases.forEach((input, expected) {
      test('"$input" → $expected', () {
        expect(HindiNumbers.parse(input), expected);
      });
    });
  });

  test('spelling variants fold together', () {
    expect(HindiNumbers.parse('chaalees'), 40);
    expect(HindiNumbers.parse('chalis'), 40);
    expect(HindiNumbers.parse('pachaas'), 50);
    expect(HindiNumbers.parse('पाँच'), 5);
    expect(HindiNumbers.parse('पांच'), 5);
    // 7 and 60 must stay different.
    expect(HindiNumbers.parse('saat'), 7);
    expect(HindiNumbers.parse('saath'), 60);
  });

  test('findAll finds numbers inside a sentence', () {
    final tokens = HindiNumbers.tokenize('aloo tees rupaye kilo');
    final spans = HindiNumbers.findAll(tokens);
    expect(spans, hasLength(1));
    expect(spans.single.value, 30);
    expect(spans.single.start, 1);
  });

  test('tokenize splits digits from units and currency', () {
    expect(HindiNumbers.tokenize('₹40/kg'), ['₹', '40', '/', 'kg']);
    expect(HindiNumbers.tokenize('500g'), ['500', 'g']);
    expect(HindiNumbers.tokenize('Rs. 40'), ['rs', '40']);
    expect(HindiNumbers.tokenize('1.100 kg'), ['1.100', 'kg']);
  });
}
