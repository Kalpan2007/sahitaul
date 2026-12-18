// test/core/rate_parser_test.dart
// Exhaustive unit tests for RateParser per PRD.md §2.4 and ARCHITECTURE.md §2.2
// Covers English, Hinglish, and Devanagari transcripts

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/bill_math.dart';
import 'package:sahitaul/core/rate_parser.dart';

void main() {
  group('RateParser — English transcripts', () {
    test('"Tomato 40 rupees kilo" → tomato, ₹40/kg', () {
      final result = RateParser.parse('Tomato 40 rupees kilo');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
      expect(result.hasWeight, isFalse);
    });

    test('"Tomatoes 40 rs per kg" → tomato, ₹40/kg', () {
      final result = RateParser.parse('Tomatoes 40 rs per kg');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });

    test('"Potato 30 rupees per kilo" → potato, ₹30/kg', () {
      final result = RateParser.parse('Potato 30 rupees per kilo');
      expect(result.item, equals('potato'));
      expect(result.ratePerKg, equals(30.0));
    });

    test('"Onion 25 rs kg" → onion, ₹25/kg', () {
      final result = RateParser.parse('Onion 25 rs kg');
      expect(result.item, equals('onion'));
      expect(result.ratePerKg, equals(25.0));
    });

    test('"Paneer 90 rupees kilo" → paneer, ₹90/kg', () {
      final result = RateParser.parse('Paneer 90 rupees kilo');
      expect(result.item, equals('paneer'));
      expect(result.ratePerKg, equals(90.0));
    });

    test('"Apple 120 rupees per kg" → apple, ₹120/kg', () {
      final result = RateParser.parse('Apple 120 rupees per kg');
      expect(result.item, equals('apple'));
      expect(result.ratePerKg, equals(120.0));
    });

    test('"Banana 50 rs per kilo" → banana, ₹50/kg', () {
      final result = RateParser.parse('Banana 50 rs per kilo');
      expect(result.item, equals('banana'));
      expect(result.ratePerKg, equals(50.0));
    });

    test('"Sugar 45 rupees kilo" → sugar, ₹45/kg', () {
      final result = RateParser.parse('Sugar 45 rupees kilo');
      expect(result.item, equals('sugar'));
      expect(result.ratePerKg, equals(45.0));
    });

    test('"Dal 80 rupees per kg" → dal, ₹80/kg', () {
      final result = RateParser.parse('Dal 80 rupees per kg');
      expect(result.item, equals('dal'));
      expect(result.ratePerKg, equals(80.0));
    });

    test('"Rice 35 rs kg" → rice, ₹35/kg', () {
      final result = RateParser.parse('Rice 35 rs kg');
      expect(result.item, equals('rice'));
      expect(result.ratePerKg, equals(35.0));
    });

    test('Decimal rate: "Tomato 40.50 rupees kilo" → ₹40.50/kg', () {
      final result = RateParser.parse('Tomato 40.50 rupees kilo');
      expect(result.ratePerKg, equals(40.5));
    });

    test('Case insensitive: "TOMATO 40 RUPEES KILO"', () {
      final result = RateParser.parse('TOMATO 40 RUPEES KILO');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });

    test('Extra words: "Please give me tomato 40 rupees per kilo"', () {
      final result = RateParser.parse('Please give me tomato 40 rupees per kilo');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });
  });

  group('RateParser — Hinglish transcripts', () {
    test('"Tamatar 40 rupaye kilo" → tomato, ₹40/kg', () {
      final result = RateParser.parse('Tamatar 40 rupaye kilo');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });

    test('"Aloo tees rupaye kilo" → potato, ₹30/kg', () {
      final result = RateParser.parse('Aloo tees rupaye kilo');
      expect(result.item, equals('potato'));
      expect(result.ratePerKg, equals(30.0));
    });

    test('"Pyaz 25 rupaye kilo" → onion, ₹25/kg', () {
      final result = RateParser.parse('Pyaz 25 rupaye kilo');
      expect(result.item, equals('onion'));
      expect(result.ratePerKg, equals(25.0));
    });

    test('"Pyaaz 20 rupaye kilo" → onion, ₹20/kg', () {
      final result = RateParser.parse('Pyaaz 20 rupaye kilo');
      expect(result.item, equals('onion'));
      expect(result.ratePerKg, equals(20.0));
    });

    test('"Seb 120 rupaye kilo" → apple, ₹120/kg', () {
      final result = RateParser.parse('Seb 120 rupaye kilo');
      expect(result.item, equals('apple'));
      expect(result.ratePerKg, equals(120.0));
    });

    test('"Kela 50 rupaye kilo" → banana, ₹50/kg', () {
      final result = RateParser.parse('Kela 50 rupaye kilo');
      expect(result.item, equals('banana'));
      expect(result.ratePerKg, equals(50.0));
    });

    test('"Chini 45 rupaye kilo" → sugar, ₹45/kg', () {
      final result = RateParser.parse('Chini 45 rupaye kilo');
      expect(result.item, equals('sugar'));
      expect(result.ratePerKg, equals(45.0));
    });

    test('Mixed: "Tamatar 40 rs kilo"', () {
      final result = RateParser.parse('Tamatar 40 rs kilo');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });
  });

  group('RateParser — Devanagari digits', () {
    test('"टमाटर ४० रुपये किलो" → tomato, ₹40/kg', () {
      final result = RateParser.parse('टमाटर ४० रुपये किलो');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });

    test('"आलू ३० रुपये किलो" → potato, ₹30/kg', () {
      final result = RateParser.parse('आलू ३० रुपये किलो');
      expect(result.item, equals('potato'));
      expect(result.ratePerKg, equals(30.0));
    });

    test('"प्याज २५ रुपये किलो" → onion, ₹25/kg', () {
      final result = RateParser.parse('प्याज २५ रुपये किलो');
      expect(result.item, equals('onion'));
      expect(result.ratePerKg, equals(25.0));
    });

    test('"पनीर ९० रुपये किलो" → paneer, ₹90/kg', () {
      final result = RateParser.parse('पनीर ९० रुपये किलो');
      expect(result.item, equals('paneer'));
      expect(result.ratePerKg, equals(90.0));
    });

    test('"सेब १२० रुपये किलो" → apple, ₹120/kg', () {
      final result = RateParser.parse('सेब १२० रुपये किलो');
      expect(result.item, equals('apple'));
      expect(result.ratePerKg, equals(120.0));
    });

    test('"केला ५० रुपये किलो" → banana, ₹50/kg', () {
      final result = RateParser.parse('केला ५० रुपये किलो');
      expect(result.item, equals('banana'));
      expect(result.ratePerKg, equals(50.0));
    });

    test('"चीनी ४५ रुपये किलो" → sugar, ₹45/kg', () {
      final result = RateParser.parse('चीनी ४५ रुपये किलो');
      expect(result.item, equals('sugar'));
      expect(result.ratePerKg, equals(45.0));
    });

    test('Mixed script: "टमाटर 40 rupees kilo"', () {
      final result = RateParser.parse('टमाटर 40 rupees kilo');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });

    test('All Devanagari digits ०-९', () {
      for (var i = 0; i <= 9; i++) {
        final devDigit = String.fromCharCode(0x0966 + i); // ०=0x0966, १=0x0967, etc.
        final input = 'टमाटर $devDigit$devDigit रुपये किलो'; // e.g., ४४
        final result = RateParser.parse(input);
        expect(result.ratePerKg, equals((i * 11).toDouble()), // 00, 11, 22, ..., 99
            reason: 'Failed for digit $i ($devDigit)');
      }
    });
  });

  group('RateParser — Weight-based rate normalization', () {
    test('"Tomato 40 rupees for 500g" → ratePerKg = 80', () {
      final result = RateParser.parse('Tomato 40 rupees for 500g');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(80.0)); // 40 * (1000/500)
      expect(result.hasWeight, isTrue);
      expect(result.weightGrams, equals(500.0));
    });

    test('"Aloo 30 rupees for aadha kilo" → ratePerKg = 60', () {
      final result = RateParser.parse('Aloo 30 rupees for aadha kilo');
      expect(result.item, equals('potato'));
      expect(result.ratePerKg, equals(60.0)); // 30 * (1000/500)
      expect(result.hasWeight, isTrue);
    });

    test('"Paneer 90 rupees for pav" → ratePerKg = 360', () {
      final result = RateParser.parse('Paneer 90 rupees for pav');
      expect(result.item, equals('paneer'));
      expect(result.ratePerKg, equals(360.0)); // 90 * (1000/250)
      expect(result.hasWeight, isTrue);
      expect(result.weightGrams, equals(250.0));
    });

    test('"Paneer 90 rupees for paav" → ratePerKg = 360', () {
      final result = RateParser.parse('Paneer 90 rupees for paav');
      expect(result.ratePerKg, equals(360.0));
    });

    test('"Tomato 10 rupees for 100g" → ratePerKg = 100', () {
      final result = RateParser.parse('Tomato 10 rupees for 100g');
      expect(result.ratePerKg, equals(100.0)); // 10 * (1000/100)
      expect(result.hasWeight, isTrue);
      expect(result.weightGrams, equals(100.0));
    });

    test('"Tomato 20 rupees for 250 gram" → ratePerKg = 80', () {
      final result = RateParser.parse('Tomato 20 rupees for 250 gram');
      expect(result.ratePerKg, equals(80.0)); // 20 * (1000/250)
      expect(result.hasWeight, isTrue);
      expect(result.weightGrams, equals(250.0));
    });

    test('"Tomato 30 rupees for 500 gram" → ratePerKg = 60', () {
      final result = RateParser.parse('Tomato 30 rupees for 500 gram');
      expect(result.ratePerKg, equals(60.0));
    });

    test('Hinglish weight: "Tamatar 40 rupaye aadha" → ratePerKg = 80', () {
      final result = RateParser.parse('Tamatar 40 rupaye aadha');
      expect(result.ratePerKg, equals(80.0));
    });

    test('Hinglish weight: "Paneer 90 rupaye paav" → ratePerKg = 360', () {
      final result = RateParser.parse('Paneer 90 rupaye paav');
      expect(result.ratePerKg, equals(360.0));
    });

    test('Devanagari weight: "टमाटर ४० रुपये ५०० ग्राम" → ratePerKg = 80', () {
      final result = RateParser.parse('टमाटर ४० रुपये ५०० ग्राम');
      expect(result.ratePerKg, equals(80.0));
      expect(result.weightGrams, equals(500.0));
    });
  });

  group('RateParser — Hindi number words', () {
    test('"Tomato bees rupaye kilo" → ₹20/kg (bees=20)', () {
      final result = RateParser.parse('Tomato bees rupaye kilo');
      expect(result.ratePerKg, equals(20.0));
    });

    test('"Tomato tees rupaye kilo" → ₹30/kg (tees=30)', () {
      final result = RateParser.parse('Tomato tees rupaye kilo');
      expect(result.ratePerKg, equals(30.0));
    });

    test('"Tomato chalis rupaye kilo" → ₹40/kg (chalis=40)', () {
      final result = RateParser.parse('Tomato chalis rupaye kilo');
      expect(result.ratePerKg, equals(40.0));
    });

    test('"Tomato pachas rupaye kilo" → ₹50/kg (pachas=50)', () {
      final result = RateParser.parse('Tomato pachas rupaye kilo');
      expect(result.ratePerKg, equals(50.0));
    });

    test('"Tomato saath rupaye kilo" → ₹60/kg (saath=60)', () {
      final result = RateParser.parse('Tomato saath rupaye kilo');
      expect(result.ratePerKg, equals(60.0));
    });

    test('"Tomato sattar rupaye kilo" → ₹70/kg (sattar=70)', () {
      final result = RateParser.parse('Tomato sattar rupaye kilo');
      expect(result.ratePerKg, equals(70.0));
    });

    test('"Tomato assi rupaye kilo" → ₹80/kg (assi=80)', () {
      final result = RateParser.parse('Tomato assi rupaye kilo');
      expect(result.ratePerKg, equals(80.0));
    });

    test('"Tomato nabbe rupaye kilo" → ₹90/kg (nabbe=90)', () {
      final result = RateParser.parse('Tomato nabbe rupaye kilo');
      expect(result.ratePerKg, equals(90.0));
    });

    test('"Tomato sau rupaye kilo" → ₹100/kg (sau=100)', () {
      final result = RateParser.parse('Tomato sau rupaye kilo');
      expect(result.ratePerKg, equals(100.0));
    });

    test('Hindi numbers 1-20', () {
      const hindiNumbers = {
        'ek': 1, 'do': 2, 'teen': 3, 'char': 4, 'paanch': 5,
        'chhah': 6, 'saat': 7, 'aath': 8, 'nau': 9, 'das': 10,
        'gyarah': 11, 'barah': 12, 'terah': 13, 'chaudah': 14, 'pandrah': 15,
        'solah': 16, 'satrah': 17, 'atharah': 18, 'unnis': 19, 'bees': 20,
      };
      for (final entry in hindiNumbers.entries) {
        final input = 'Tomato ${entry.key} rupaye kilo';
        final result = RateParser.parse(input);
        expect(result.ratePerKg, equals(entry.value.toDouble()),
            reason: 'Failed for ${entry.key}=${entry.value}');
      }
    });

    test('Chaar variant: "Tomato chaar rupaye kilo" → ₹4/kg', () {
      final result = RateParser.parse('Tomato chaar rupaye kilo');
      expect(result.ratePerKg, equals(4.0));
    });

    test('Panch variant: "Tomato panch rupaye kilo" → ₹5/kg', () {
      final result = RateParser.parse('Tomato panch rupaye kilo');
      expect(result.ratePerKg, equals(5.0));
    });

    test('Chhe variant: "Tomato chhe rupaye kilo" → ₹6/kg', () {
      final result = RateParser.parse('Tomato chhe rupaye kilo');
      expect(result.ratePerKg, equals(6.0));
    });

    test('Chaalis variant: "Tomato chaalis rupaye kilo" → ₹40/kg', () {
      final result = RateParser.parse('Tomato chaalis rupaye kilo');
      expect(result.ratePerKg, equals(40.0));
    });
  });

  group('RateParser — Rupee symbol (₹) support', () {
    test('"Tomato ₹40 per kg" → ₹40/kg', () {
      final result = RateParser.parse('Tomato ₹40 per kg');
      expect(result.ratePerKg, equals(40.0));
    });

    test('"Tomato ₹40/kg" → ₹40/kg', () {
      final result = RateParser.parse('Tomato ₹40/kg');
      expect(result.ratePerKg, equals(40.0));
    });

    test('"टमाटर ₹४० किलो" → ₹40/kg', () {
      final result = RateParser.parse('टमाटर ₹४० किलो');
      expect(result.ratePerKg, equals(40.0));
    });
  });

  group('RateParser — Item aliases', () {
    test('Plural: "Tomatoes 40 rupees kilo" → tomato', () {
      final result = RateParser.parse('Tomatoes 40 rupees kilo');
      expect(result.item, equals('tomato'));
    });

    test('Alias: "Aloo 30 rupees kilo" → potato', () {
      final result = RateParser.parse('Aloo 30 rupees kilo');
      expect(result.item, equals('potato'));
    });

    test('Alias: "Pyaz 25 rupees kilo" → onion', () {
      final result = RateParser.parse('Pyaz 25 rupees kilo');
      expect(result.item, equals('onion'));
    });

    test('Alias: "Pyaaz 25 rupees kilo" → onion', () {
      final result = RateParser.parse('Pyaaz 25 rupees kilo');
      expect(result.item, equals('onion'));
    });

    test('Alias: "Seb 120 rupees kilo" → apple', () {
      final result = RateParser.parse('Seb 120 rupees kilo');
      expect(result.item, equals('apple'));
    });

    test('Alias: "Kela 50 rupees kilo" → banana', () {
      final result = RateParser.parse('Kela 50 rupees kilo');
      expect(result.item, equals('banana'));
    });

    test('Alias: "Chini 45 rupees kilo" → sugar', () {
      final result = RateParser.parse('Chini 45 rupees kilo');
      expect(result.item, equals('sugar'));
    });

    test('Unknown item defaults to "unknown"', () {
      final result = RateParser.parse('XYZ 40 rupees kilo');
      expect(result.item, equals('unknown'));
    });
  });

  group('RateParser — Edge cases', () {
    test('Empty string → ratePerKg=0, item=unknown', () {
      final result = RateParser.parse('');
      expect(result.ratePerKg, equals(0.0));
      expect(result.item, equals('unknown'));
    });

    test('No rate found → ratePerKg=0', () {
      final result = RateParser.parse('Tomato kilo');
      expect(result.ratePerKg, equals(0.0));
      expect(result.item, equals('tomato'));
    });

    test('Only rate, no item → item=unknown', () {
      final result = RateParser.parse('40 rupees kilo');
      expect(result.ratePerKg, equals(40.0));
      expect(result.item, equals('unknown'));
    });

    test('Multiple items — first match wins', () {
      final result = RateParser.parse('Tomato potato 40 rupees kilo');
      expect(result.item, equals('tomato'));
    });

    test('Rate at end: "for tomato 40 rupees kilo"', () {
      final result = RateParser.parse('for tomato 40 rupees kilo');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });

    test('Whitespace handling', () {
      final result = RateParser.parse('  Tomato   40   rupees   kilo  ');
      expect(result.item, equals('tomato'));
      expect(result.ratePerKg, equals(40.0));
    });
  });

  group('RateParser — Integration with BillMath', () {
    test('Parsed rate works with BillMath.calculateTotal', () {
      final parsed = RateParser.parse('Tomato 40 rupees kilo');
      final total = BillMath.calculateTotal(1000, parsed.ratePerKg);
      expect(total, equals(40.0));
    });

    test('Weight-normalized rate works with BillMath', () {
      // "250 gram ka 30 rupaya" → ratePerKg = 120
      final parsed = RateParser.parse('Paneer 30 rupees for 250 gram');
      expect(parsed.ratePerKg, equals(120.0));
      expect(parsed.hasWeight, isTrue);

      // 250g at this rate = ₹30
      final total = BillMath.calculateTotal(250, parsed.ratePerKg);
      expect(total, equals(30.0));

      // 1000g at this rate = ₹120
      final totalKg = BillMath.calculateTotal(1000, parsed.ratePerKg);
      expect(totalKg, equals(120.0));
    });
  });
}