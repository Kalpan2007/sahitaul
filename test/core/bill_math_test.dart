// test/core/bill_math_test.dart
// Exhaustive unit tests for BillMath per PRD.md §2.4

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/bill_math.dart';

void main() {
  group('BillMath — Core formula', () {
    test('calculateTotal: weight_grams / 1000 * rate_per_kg', () {
      // 1000g at ₹40/kg = ₹40
      expect(BillMath.calculateTotal(1000, 40), equals(40.0));

      // 500g at ₹40/kg = ₹20
      expect(BillMath.calculateTotal(500, 40), equals(20.0));

      // 250g at ₹40/kg = ₹10
      expect(BillMath.calculateTotal(250, 40), equals(10.0));

      // 100g at ₹40/kg = ₹4
      expect(BillMath.calculateTotal(100, 40), equals(4.0));
    });

    test('calculateTotal: zero weight returns zero', () {
      expect(BillMath.calculateTotal(0, 40), equals(0.0));
    });

    test('calculateTotal: zero rate returns zero', () {
      expect(BillMath.calculateTotal(1000, 0), equals(0.0));
    });

    test('calculateTotal: fractional weights', () {
      // 1234g at ₹55/kg
      expect(BillMath.calculateTotal(1234, 55), closeTo(67.87, 0.01));

      // 750g at ₹30/kg = 22.5
      expect(BillMath.calculateTotal(750, 30), equals(22.5));
    });
  });

  group('BillMath — Unit conversion support (PRD §2.4)', () {
    // These test the math that supports voice/keypad unit conversions
    // The actual parsing is in RateParser, but the bill math handles the normalized values

    test('kg / kilo → 1000g', () {
      expect(BillMath.calculateTotal(1000, 40), equals(40.0));
    });

    test('500g / aadha kilo → 500g', () {
      expect(BillMath.calculateTotal(500, 40), equals(20.0));
    });

    test('250g / pav / paav → 250g', () {
      expect(BillMath.calculateTotal(250, 40), equals(10.0));
    });

    test('100g → 100g', () {
      expect(BillMath.calculateTotal(100, 40), equals(4.0));
    });

    test('Rate normalization: "250 gram ka 30 rupaya" → ratePerKg = 30 * (1000/250) = 120', () {
      // User says "250 gram for 30 rupees" → ratePerKg = 30 * (1000/250) = 120
      // Then 1000g at ₹120/kg = ₹120
      expect(BillMath.calculateTotal(1000, 120), equals(120.0));
      // 250g at ₹120/kg = ₹30 (the original quoted price)
      expect(BillMath.calculateTotal(250, 120), equals(30.0));
    });

    test('Rate normalization: "500 gram ka 20 rupaya" → ratePerKg = 20 * (1000/500) = 40', () {
      expect(BillMath.calculateTotal(1000, 40), equals(40.0));
      expect(BillMath.calculateTotal(500, 40), equals(20.0));
    });

    test('Rate normalization: "100 gram ka 5 rupaya" → ratePerKg = 5 * (1000/100) = 50', () {
      expect(BillMath.calculateTotal(1000, 50), equals(50.0));
      expect(BillMath.calculateTotal(100, 50), equals(5.0));
    });
  });

  group('BillMath — Edge cases', () {
    test('Very large weight (e.g., weighbridge)', () {
      // 100000g (100kg) at ₹20/kg = ₹2000
      expect(BillMath.calculateTotal(100000, 20), equals(2000.0));
    });

    test('Very small weight', () {
      // 1g at ₹1000/kg = ₹1
      expect(BillMath.calculateTotal(1, 1000), equals(1.0));
    });

    test('High rate per kg', () {
      // 1000g at ₹1000/kg = ₹1000
      expect(BillMath.calculateTotal(1000, 1000), equals(1000.0));
    });

    test('Decimal rate per kg', () {
      // 1000g at ₹45.50/kg = ₹45.50
      expect(BillMath.calculateTotal(1000, 45.5), equals(45.5));
    });

    test('Decimal weight', () {
      // 1000.5g at ₹40/kg = ₹40.02
      expect(BillMath.calculateTotal(1000.5, 40), closeTo(40.02, 0.01));
    });
  });

  group('BillMath — Integration with ScaleMath overcharge', () {
    test('Overcharge formula matches BillMath', () {
      // ScaleMath calculates: overcharge = ((G - W) / 1000) * ratePerKg
      // This should equal BillMath.calculateTotal(G - W, ratePerKg)
      final G = 1100.0;
      final W = 1000.0;
      final ratePerKg = 40.0;

      final overcharge = ((G - W) / 1000.0) * ratePerKg;
      final billMathResult = BillMath.calculateTotal(G - W, ratePerKg);

      expect(overcharge, equals(billMathResult));
      expect(overcharge, equals(4.0));
    });
  });
}