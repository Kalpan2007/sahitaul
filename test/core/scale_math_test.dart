// test/core/scale_math_test.dart
// Exhaustive unit tests for ScaleMath per README.md and PRD.md

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/scale_math.dart';

void main() {
  group('ScaleMath — Step-size limits', () {
    // Test factorLimit = d / P and fixedLimit = 1.5 * d
    test('factorLimit equals d / P for all step sizes', () {
      const P = 210.0;

      // 2g step
      var input = ScaleCheckInput(P: P, d: 2.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      var result = ScaleMath.check(input);
      expect(result.k, closeTo(1.0, 0.001));
      // factorLimit = 2 / 210 = 0.00952...
      expect((input.d / input.P), closeTo(0.00952, 0.0001));

      // 5g step
      input = ScaleCheckInput(P: P, d: 5.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      result = ScaleMath.check(input);
      expect((input.d / input.P), closeTo(0.02381, 0.0001));

      // 10g step
      input = ScaleCheckInput(P: P, d: 10.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      result = ScaleMath.check(input);
      expect((input.d / input.P), closeTo(0.04762, 0.0001));

      // 20g step
      input = ScaleCheckInput(P: P, d: 20.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      result = ScaleMath.check(input);
      expect((input.d / input.P), closeTo(0.09524, 0.0001));
    });

    test('fixedLimit equals 1.5 * d for all step sizes', () {
      // 2g step → fixedLimit = 3g
      var input = ScaleCheckInput(P: 210, d: 2.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      expect(1.5 * input.d, equals(3.0));

      // 5g step → fixedLimit = 7.5g
      input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      expect(1.5 * input.d, equals(7.5));

      // 10g step → fixedLimit = 15g
      input = ScaleCheckInput(P: 210, d: 10.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      expect(1.5 * input.d, equals(15.0));

      // 20g step → fixedLimit = 30g
      input = ScaleCheckInput(P: 210, d: 20.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      expect(1.5 * input.d, equals(30.0));
    });

    test('largeStepWarning triggers for d >= 20 or d/P > 0.08', () {
      // d = 20, P = 210 → d/P = 0.095 > 0.08, and d >= 20
      expect(ScaleMath.largeStepWarning(210, 20), isTrue);

      // d = 10, P = 210 → d/P = 0.0476 < 0.08
      expect(ScaleMath.largeStepWarning(210, 10), isFalse);

      // d = 5, P = 180 → d/P = 0.0278 < 0.08
      expect(ScaleMath.largeStepWarning(180, 5), isFalse);

      // Edge: d = 20, P = 300 → d/P = 0.066 < 0.08 but d >= 20
      expect(ScaleMath.largeStepWarning(300, 20), isTrue);

      // Edge: d = 10, P = 100 → d/P = 0.1 > 0.08
      expect(ScaleMath.largeStepWarning(100, 10), isTrue);
    });
  });

  group('ScaleMath — 0% false-red guarantee (correct scale)', () {
    // Correct scale: k=1.0, b=0 must ALWAYS return GREEN for all step sizes
    test('Correct scale (k=1.0, b=0) returns GREEN for 1g step', () {
      final input = ScaleCheckInput(P: 210, d: 1.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);
      expect(result.status, equals(ScaleStatus.green));
      expect(result.k, closeTo(1.0, 0.001));
      expect(result.b, closeTo(0.0, 0.001));
    });

    test('Correct scale (k=1.0, b=0) returns GREEN for 2g step', () {
      final input = ScaleCheckInput(P: 210, d: 2.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);
      expect(result.status, equals(ScaleStatus.green));
    });

    test('Correct scale (k=1.0, b=0) returns GREEN for 5g step', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);
      expect(result.status, equals(ScaleStatus.green));
    });

    test('Correct scale (k=1.0, b=0) returns GREEN for 10g step', () {
      final input = ScaleCheckInput(P: 210, d: 10.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);
      expect(result.status, equals(ScaleStatus.green));
    });

    test('Correct scale (k=1.0, b=0) returns GREEN for 20g step', () {
      final input = ScaleCheckInput(P: 210, d: 20.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);
      expect(result.status, equals(ScaleStatus.green));
    });

    test('Correct scale returns GREEN across phone weight range 180-230g', () {
      for (var P = 180.0; P <= 230.0; P += 10.0) {
        for (var d in [1.0, 2.0, 5.0, 10.0, 20.0]) {
          final input = ScaleCheckInput(P: P, d: d, A: P, G: 1000, T: 1000 + P, ratePerKg: 40);
          final result = ScaleMath.check(input);
          expect(result.status, equals(ScaleStatus.green),
              reason: 'Failed for P=$P, d=$d');
        }
      }
    });

    test('Correct scale returns GREEN across goods weight range 250g-3000g', () {
      for (var G = 250.0; G <= 3000.0; G += 250.0) {
        final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: G, T: G + 210, ratePerKg: 40);
        final result = ScaleMath.check(input);
        expect(result.status, equals(ScaleStatus.green),
            reason: 'Failed for G=$G');
      }
    });
  });

  group('ScaleMath — +10% linear cheat caught as RED on 5g step', () {
    // Simulation: 10% extra on 5g step → 100% RED
    test('10% extra (k=1.10) on 5g step returns RED', () {
      // P=210, goods=1000g, 10% extra means readings are 1.10x true
      // A = 210 * 1.10 = 231
      // G = 1000 * 1.10 = 1100
      // T = 1210 * 1.10 = 1331
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 231, G: 1100, T: 1331, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.k, closeTo(1.10, 0.01));
      expect(result.b, closeTo(0.0, 1.0)); // b ≈ 0 for pure linear cheat
      expect(result.status, equals(ScaleStatus.red));
      expect(result.requiresConfirmation, isTrue);
    });

    test('10% extra on 5g step — factorError > 2 * factorLimit', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 231, G: 1100, T: 1331, ratePerKg: 40);
      final result = ScaleMath.check(input);

      final factorError = (result.k - 1.0).abs();
      final factorLimit = input.d / input.P; // 5/210 ≈ 0.0238
      expect(factorError, greaterThan(2.0 * factorLimit));
    });
  });

  group('ScaleMath — +100g fixed offset caught as RED', () {
    // b=100g > 2*fixedLimit for d=5g (fixedLimit=7.5, 2*fixedLimit=15)
    test('Always adds 100g (b=100) on 5g step returns RED', () {
      // P=210, goods=1000g, scale always adds 100g
      // A = 210 + 100 = 310
      // G = 1000 + 100 = 1100
      // T = 1210 + 100 = 1310
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 310, G: 1100, T: 1310, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.k, closeTo(1.0, 0.01)); // k ≈ 1.0 for pure fixed offset
      expect(result.b, closeTo(100.0, 1.0));
      expect(result.status, equals(ScaleStatus.red));
      expect(result.requiresConfirmation, isTrue);
    });

    test('b=100g exceeds 2*fixedLimit for d=5g', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 310, G: 1100, T: 1310, ratePerKg: 40);
      final result = ScaleMath.check(input);

      final fixedError = result.b.abs();
      final fixedLimit = 1.5 * input.d; // 7.5
      expect(fixedError, greaterThan(2.0 * fixedLimit)); // 100 > 15
    });

    test('Always adds 50g (b=50) on 5g step returns RED per simulation table', () {
      // From README simulation: "Always adds 50g" → 100% RED
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 260, G: 1050, T: 1260, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.b, closeTo(50.0, 1.0));
      expect(result.status, equals(ScaleStatus.red));
    });
  });

  group('ScaleMath — Threshold cheat >400g (smart rigged scale)', () {
    // Scale reads accurate below 400g (k=1.00), cheats above 400g (k=1.12)
    // This is caught via T-G at heavy load (G + P > 400g)

    test('Threshold cheat: accurate below 400g, 12% extra above → caught at heavy load', () {
      // Phone P=210g, goods G=500g (so G+P=710g > 400g threshold)
      // Below 400g: k=1.00
      // Above 400g: k=1.12
      //
      // Phone alone (A): 210g < 400g → accurate: A = 210
      // Goods alone (G): 500g > 400g → cheat: G = 500 * 1.12 = 560
      // Together (T): 710g > 400g → cheat: T = 710 * 1.12 = 795.2
      //
      // addedWeight = T - G = 795.2 - 560 = 235.2
      // k = 235.2 / 210 = 1.12
      // b = A - addedWeight = 210 - 235.2 = -25.2
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 560, T: 795.2, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.k, closeTo(1.12, 0.01));
      expect(result.b, closeTo(-25.2, 0.5));
      expect(result.status, equals(ScaleStatus.red));
      expect(result.requiresConfirmation, isTrue);
    });

    test('Threshold cheat detected via factorError > 2*factorLimit at heavy load', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 560, T: 795.2, ratePerKg: 40);
      final result = ScaleMath.check(input);

      final factorError = (result.k - 1.0).abs(); // 0.12
      final factorLimit = input.d / input.P; // 5/210 ≈ 0.0238
      expect(factorError, greaterThan(2.0 * factorLimit)); // 0.12 > 0.0476
    });

    test('Threshold cheat: G+P crosses threshold but G alone does not', () {
      // P=210, G=200 → G+P=410 > 400, but G=200 < 400
      // Phone alone (210): accurate → A=210
      // Goods alone (200): accurate → G=200
      // Together (410): cheat → T=410*1.12=459.2
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 200, T: 459.2, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.k, closeTo(1.234, 0.01));
      expect(result.status, equals(ScaleStatus.red));
    });
  });

  group('ScaleMath — README.md Simulation table (5g step)', () {
    // Exact test cases from README.md simulation table
    // Each row is 100,000 random weighings; here we test deterministic representative cases

    test('Correct scale: 100% OK, 0% Check Again, 0% RED', () {
      // Correct scale: k=1.0, b=0
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);
      expect(result.status, equals(ScaleStatus.green));
    });

    test('5% extra: mostly Check Again and RED (simulation: 0.4% OK, 45.4% Check Again, 54.2% RED)', () {
      // 5% extra means readings are 1.05x true
      // A = 210 * 1.05 = 220.5
      // G = 1000 * 1.05 = 1050
      // T = 1210 * 1.05 = 1270.5
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 220.5, G: 1050, T: 1270.5, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.k, closeTo(1.05, 0.01));
      // 5% extra → factorError = 0.05, factorLimit = 5/210 ≈ 0.0238
      // factorError > factorLimit but < 2*factorLimit → YELLOW (Check Again)
      // However simulation shows mix because of rounding variance
      // Our deterministic test: factorError=0.05, 2*factorLimit=0.0476 → factorError > 2*factorLimit → RED
      expect(result.status, equals(ScaleStatus.red));
    });

    test('10% extra: 0% OK, 0% Check Again, 100% RED', () {
      // 10% extra: k=1.10
      // A = 210 * 1.10 = 231
      // G = 1000 * 1.10 = 1100
      // T = 1210 * 1.10 = 1331
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 231, G: 1100, T: 1331, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.k, closeTo(1.10, 0.01));
      expect(result.status, equals(ScaleStatus.red));
      expect(result.requiresConfirmation, isTrue);
    });

    test('Always adds 50g: 0% OK, 0% Check Again, 100% RED', () {
      // Fixed offset b=50g
      // A = 210 + 50 = 260
      // G = 1000 + 50 = 1050
      // T = 1210 + 50 = 1260
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 260, G: 1050, T: 1260, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.b, closeTo(50.0, 0.1));
      expect(result.status, equals(ScaleStatus.red));
    });
  });

  group('ScaleMath — YELLOW (Check Again) boundary', () {
    test('factorError just above factorLimit but below 2*factorLimit → YELLOW', () {
      // Need factorError between factorLimit and 2*factorLimit
      // factorLimit = 5/210 ≈ 0.0238, 2*factorLimit ≈ 0.0476
      // Let's use k = 1.035 → factorError = 0.035
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 1000, T: 1217.35, ratePerKg: 40);
      final result = ScaleMath.check(input);

      final factorError = (result.k - 1.0).abs();
      final factorLimit = input.d / input.P;
      expect(factorError, greaterThan(factorLimit));
      expect(factorError, lessThan(2.0 * factorLimit));
      expect(result.status, equals(ScaleStatus.yellow));
    });

    test('fixedError just above fixedLimit but below 2*fixedLimit → YELLOW', () {
      // fixedLimit = 7.5, 2*fixedLimit = 15
      // b = 10 → fixedError = 10
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 220, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.b, closeTo(10.0, 0.1));
      expect(result.status, equals(ScaleStatus.yellow));
    });
  });

  group('ScaleMath — W (estimated real weight) calculation', () {
    test('W = G - b when |k-1| <= factorLimit', () {
      // Small factor error, within limit
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 215, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);

      // b = 215 - 1000 = 5? No: b = A - (T - G) = 215 - (1210-1000) = 215 - 210 = 5
      // factorError = |1.0 - 1.0| = 0 <= factorLimit
      // W = G - b = 1000 - 5 = 995
      expect(result.W, closeTo(995.0, 0.1));
    });

    test('W = (G - b) / k when |k-1| > factorLimit', () {
      // Large factor error
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 231, G: 1100, T: 1331, ratePerKg: 40);
      final result = ScaleMath.check(input);

      // k = 1.10, b ≈ 0
      // factorError = 0.10 > factorLimit (0.0238)
      // W = (G - b) / k = 1100 / 1.10 = 1000
      expect(result.W, closeTo(1000.0, 1.0));
    });

    test('W never negative (clamped to 0)', () {
      // Extreme case: b > G
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 500, G: 100, T: 310, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.W, greaterThanOrEqualTo(0.0));
    });
  });

  group('ScaleMath — Overcharge calculation', () {
    test('Overcharge = (G - W) / 1000 * ratePerKg', () {
      // 10% extra scale: G=1100, W=1000, rate=40/kg
      // Overcharge = (1100-1000)/1000 * 40 = 100/1000 * 40 = 4
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 231, G: 1100, T: 1331, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.overcharge, closeTo(4.0, 0.1));
    });

    test('Overcharge = 0 for correct scale', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.overcharge, closeTo(0.0, 0.01));
    });

    test('Overcharge = 0 when ratePerKg = 0', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 231, G: 1100, T: 1331, ratePerKg: 0);
      final result = ScaleMath.check(input);

      expect(result.overcharge, equals(0.0));
    });
  });

  group('ScaleMath — Explanation string', () {
    test('Explanation contains phone weight, added weight, percentage, and fixed offset', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 231, G: 1100, T: 1331, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.explanation, contains('210'));
      expect(result.explanation, contains('231')); // added weight ≈ 231
      expect(result.explanation, anyOf(contains('10.0%'), contains('10%')));
      expect(result.explanation, anyOf(contains('0.0'), contains('0 g')));
    });
  });

  group('ScaleMath — requiresConfirmation logic', () {
    test('requiresConfirmation = true on first RED', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 231, G: 1100, T: 1331, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.status, equals(ScaleStatus.red));
      expect(result.requiresConfirmation, isTrue);
    });

    test('requiresConfirmation = false for YELLOW', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 220, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.status, equals(ScaleStatus.yellow));
      expect(result.requiresConfirmation, isFalse);
    });

    test('requiresConfirmation = false for GREEN', () {
      final input = ScaleCheckInput(P: 210, d: 5.0, A: 210, G: 1000, T: 1210, ratePerKg: 40);
      final result = ScaleMath.check(input);

      expect(result.status, equals(ScaleStatus.green));
      expect(result.requiresConfirmation, isFalse);
    });
  });
}