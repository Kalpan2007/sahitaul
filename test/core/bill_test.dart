// Testing.md §3.3. Golden cases come from test/fixtures/bill_cases.json;
// the cases below come straight from PRD §5.1 and Testing.md §5.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/bill.dart';

import 'fixture_utils.dart';

const fixturePath = 'test/fixtures/bill_cases.json';

void main() {
  group('PRD §5.1', () {
    test('1100 g at ₹40/kg → ₹44.00 and the working line', () {
      final r = computeBill(1100, 40);
      expect(r.totalRupees, 44.00);
      expect(formatRupees(r.totalRupees!), '₹44.00');
      expect(r.workingLine, '1.100 kg × ₹40/kg');
    });

    test('250 g at ₹360/kg → ₹90.00', () {
      expect(computeBill(250, 360).totalRupees, 90.00);
    });

    test('rounds to the paisa', () {
      expect(computeBill(333, 37).totalRupees, 12.32); // 12.321
      expect(computeBill(125, 0.1).totalRupees, 0.01); // 0.0125
      expect(computeBill(1, 1).totalRupees, 0.00);
    });

    test('errors, in order', () {
      expect(computeBill(0, 40).error, BillError.weightNotPositive);
      expect(computeBill(-5, 0).error, BillError.weightNotPositive);
      expect(computeBill(50001, 40).error, BillError.weightOutOfRange);
      expect(computeBill(50000, 40).isValid, isTrue);
      expect(computeBill(1000, 0).error, BillError.rateNotPositive);
      expect(computeBill(1000, -1).error, BillError.rateNotPositive);
    });

    test('formatting', () {
      expect(formatRupees(123456.5), '₹1,23,456.50');
      expect(formatRatePerKg(42.5), '₹42.50/kg');
      expect(formatGrams(1100), '1,100 g');
      expect(formatGrams(250.5), '250.5 g');
      expect(formatKg(250), '0.250 kg');
    });
  });

  group('golden bill cases', () {
    final file = File(fixturePath);
    if (!file.existsSync()) {
      test(
        'bill_cases.json',
        () {},
        skip: '$fixturePath is missing (AUDIT.md E4)',
      );
      return;
    }
    final cases = fixtureCases(jsonDecode(file.readAsStringSync()));
    for (final (i, c) in cases.indexed) {
      test((c['name'] ?? 'case $i').toString(), () {
        final input = c.containsKey('input') ? asMap(c['input']) : c;
        final expected = c.containsKey('expected') ? asMap(c['expected']) : c;
        final r = computeBill(
          numAt(input, ['weightGrams', 'weight_g', 'weight'])!,
          numAt(input, ['ratePerKg', 'rate_per_kg', 'rate'])!,
        );
        expect(r.error?.code, valueAt(expected, ['error']));
        expectClose(
          r.totalRupees,
          valueAt(expected, ['totalRupees', 'total_rupees', 'total']),
          0.001,
          'total',
        );
      });
    }
  });
}
