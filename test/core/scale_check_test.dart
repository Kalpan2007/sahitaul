import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/scale_check.dart';

ScaleCheckResult run(
  double p,
  double a,
  double g,
  double t, {
  double d = 5,
  double? rate,
}) => scaleCheck(
  ScaleCheckInput(
    phoneWeight: p,
    step: d,
    readingA: a,
    readingG: g,
    readingT: t,
    ratePerKg: rate,
  ),
);

void main() {
  group('Testing.md §3.1 named cases', () {
    test('correct scale → GREEN, ₹0', () {
      final r = run(210, 210, 1000, 1210, rate: 40);
      expect(r.status, ScaleStatus.green);
      expect(r.estimatedRealWeight, 1000);
      expect(r.overchargeRupees, 0);
      expect(r.k, closeTo(1.0, 0.0001));
      expect(r.b, closeTo(0, 0.01));
    });

    test('shows 10% extra, 5 g step → RED, about 1,004.3 g, ₹3.83', () {
      // Real phone 210 g, real goods 1,000 g, scale ×1.1, rounded to 5 g.
      final r = run(210, 230, 1100, 1330, rate: 40);
      expect(r.status, ScaleStatus.red);
      expect(r.estimatedRealWeight, closeTo(1004.3, 0.01));
      expect(r.overchargeRupees, closeTo(3.83, 0.01));
    });

    test('always adds 100 g → RED, b = 100, ₹4.00', () {
      final r = run(210, 310, 1100, 1310, rate: 40);
      expect(r.status, ScaleStatus.red);
      expect(r.b, closeTo(100, 0.01));
      expect(r.estimatedRealWeight, closeTo(1000, 0.01));
      expect(r.overchargeRupees, closeTo(4.00, 0.01));
    });

    test('exactly 2 steps off → YELLOW, no weight or overcharge', () {
      final r = run(210, 220, 1000, 1220, rate: 40);
      expect(r.status, ScaleStatus.yellow);
      expect(r.estimatedRealWeight, isNull);
      expect(r.overchargeRupees, isNull);
    });

    test('3 steps off → RED', () {
      expect(run(210, 225, 1000, 1225).status, ScaleStatus.red);
    });

    test('shows 5% less on a 5 g step → YELLOW', () {
      // 210 × 0.95 = 199.5 → 200; 1000 × 0.95 = 950; 1210 × 0.95 → 1150.
      expect(run(210, 200, 950, 1150).status, ScaleStatus.yellow);
    });

    test('20 g step → large step warning', () {
      final r = run(210, 200, 1000, 1200, d: 20);
      expect(r.largeStepWarning, isTrue);
      expect(r.isValid, isTrue);
    });

    test('T less than G → READINGS_INCONSISTENT', () {
      expect(
        run(210, 210, 1000, 900).error,
        ScaleCheckError.readingsInconsistent,
      );
    });

    test('phone weight 50 g → PHONE_WEIGHT_OUT_OF_RANGE', () {
      expect(
        run(50, 50, 1000, 1050).error,
        ScaleCheckError.phoneWeightOutOfRange,
      );
    });

    test('a reading of 0 → READING_NOT_POSITIVE', () {
      expect(run(210, 0, 1000, 1210).error, ScaleCheckError.readingNotPositive);
    });
  });

  group('rules', () {
    test('validation order: phone weight is checked before readings', () {
      expect(run(50, 0, 0, 0).error, ScaleCheckError.phoneWeightOutOfRange);
    });

    test('phone weight limits 100 and 400 are allowed', () {
      expect(run(100, 100, 1000, 1100).isValid, isTrue);
      expect(run(400, 400, 1000, 1400).isValid, isTrue);
      expect(run(99, 99, 1000, 1099).isValid, isFalse);
      expect(run(401, 401, 1000, 1401).isValid, isFalse);
    });

    test('added outside 0.5P..1.5P is inconsistent', () {
      expect(
        run(200, 200, 1000, 1099).error,
        ScaleCheckError.readingsInconsistent,
      );
      expect(
        run(200, 200, 1000, 1301).error,
        ScaleCheckError.readingsInconsistent,
      );
      expect(run(200, 200, 1000, 1100).isValid, isTrue);
    });

    test('exactly 1 step of gain is GREEN, just over is YELLOW', () {
      expect(run(210, 215, 1000, 1215).status, ScaleStatus.green);
      expect(run(210, 216, 1000, 1216).status, ScaleStatus.yellow);
    });

    test('offset of exactly 1.5d is GREEN, exactly 3d is YELLOW', () {
      // b = A - added
      expect(run(210, 217.5, 1000, 1210).status, ScaleStatus.green);
      expect(run(210, 225, 1000, 1210).status, ScaleStatus.yellow);
      expect(run(210, 225.1, 1000, 1210).status, ScaleStatus.red);
    });

    test('no rate → overcharge is null', () {
      expect(run(210, 310, 1100, 1310).overchargeRupees, isNull);
      expect(run(210, 210, 1000, 1210).overchargeRupees, isNull);
    });

    test('scale shows less → negative overcharge and a message', () {
      final r = run(210, 110, 900, 1110, rate: 40);
      expect(r.status, ScaleStatus.red);
      expect(r.overchargeRupees, lessThan(0));
      expect(ScaleCheckText.explain(r), contains(ScaleCheckText.showsLess));
    });

    test('RED with W below zero is clamped to 0', () {
      final r = run(210, 900, 500, 710);
      expect(r.status, ScaleStatus.red);
      expect(r.estimatedRealWeight, 0);
    });

    test('percent off is rounded to 1 decimal place', () {
      expect(run(210, 230, 1100, 1330).percentOff, 9.5);
    });
  });

  group('second test (PRD §4.7)', () {
    final red = run(210, 230, 1100, 1330);
    final green = run(210, 210, 1000, 1210);
    final yellow = run(210, 220, 1000, 1220);

    test('first RED asks for a second test', () {
      expect(needsSecondTest(red), isTrue);
      expect(needsSecondTest(green), isFalse);
      expect(needsSecondTest(yellow), isFalse);
    });

    test('RED + RED → final RED, confirmed', () {
      final v = combineTests(red, second: red);
      expect(v.status, ScaleStatus.red);
      expect(v.confirmation, Confirmation.confirmed);
      expect(v.isConfirmedRed, isTrue);
    });

    test('RED + GREEN → final YELLOW, tests did not agree', () {
      final v = combineTests(red, second: green);
      expect(v.status, ScaleStatus.yellow);
      expect(v.confirmation, Confirmation.disagreed);
    });

    test('RED + YELLOW → final YELLOW', () {
      expect(combineTests(red, second: yellow).status, ScaleStatus.yellow);
    });

    test('RED + skip → RED, not confirmed', () {
      final v = combineTests(red);
      expect(v.status, ScaleStatus.red);
      expect(v.confirmation, Confirmation.notConfirmed);
      expect(v.isConfirmedRed, isFalse);
    });

    test('GREEN alone is final', () {
      final v = combineTests(green);
      expect(v.status, ScaleStatus.green);
      expect(v.confirmation, Confirmation.single);
    });
  });

  group('explanations (PRD §4.8)', () {
    test('gain', () {
      expect(
        ScaleCheckText.explain(run(210, 230, 1100, 1330)),
        contains('Your 210 g phone added 230 g, which is 9.5% extra.'),
      );
    });

    test('offset', () {
      expect(
        ScaleCheckText.explain(run(210, 310, 1100, 1310)),
        contains(
          'With only your phone on it, the scale showed 310 g instead of 210 g.',
        ),
      );
    });

    test('green', () {
      expect(ScaleCheckText.explain(run(210, 210, 1000, 1210)), [
        'Your phone added exactly its own weight. This scale looks right.',
      ]);
    });

    test('verdict words', () {
      expect(ScaleCheckText.verdictWord(ScaleStatus.green), 'OK');
      expect(ScaleCheckText.verdictWord(ScaleStatus.yellow), 'Check again');
      expect(ScaleCheckText.verdictWord(ScaleStatus.red), 'Scale looks wrong');
    });
  });
}
