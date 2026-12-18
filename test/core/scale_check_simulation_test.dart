// TESTING.md §3.2 — simulated weighings with a fixed seed.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/scale_check.dart';

const runs = 20000;

/// Counts of each status over [runs] simulated weighings on a scale that
/// shows `k × real + b`, rounded to step [d].
Map<ScaleStatus, int> simulate(double k, double b, double d, int seed) {
  final rng = Random(seed);
  double show(double x) => ((k * x + b) / d).round() * d;
  final counts = {for (final s in ScaleStatus.values) s: 0};
  for (var i = 0; i < runs; i++) {
    final p = 180 + rng.nextDouble() * 50;
    final w = 250 + rng.nextDouble() * 2750;
    final r = scaleCheck(
      ScaleCheckInput(
        phoneWeight: p,
        step: d,
        readingA: show(p),
        readingG: show(w),
        readingT: show(w + p),
      ),
    );
    expect(r.isValid, isTrue, reason: 'P=$p W=$w gave ${r.error}');
    counts[r.status!] = counts[r.status!]! + 1;
  }
  return counts;
}

void main() {
  for (final d in [1.0, 2.0, 5.0, 10.0, 20.0]) {
    test('correct scale, d = $d → 0 RED and 0 YELLOW', () {
      final c = simulate(1.00, 0, d, 1000 + d.toInt());
      expect(c[ScaleStatus.red], 0);
      expect(c[ScaleStatus.yellow], 0);
    });
  }

  for (final d in [2.0, 5.0]) {
    test('10% extra, d = $d → 100% RED', () {
      expect(simulate(1.10, 0, d, 2000 + d.toInt())[ScaleStatus.red], runs);
    });
  }

  test('20% extra, d = 10 → 100% RED', () {
    expect(simulate(1.20, 0, 10, 3010)[ScaleStatus.red], runs);
  });

  for (final d in [2.0, 5.0, 10.0]) {
    test('adds 50 g, d = $d → 100% RED', () {
      expect(simulate(1.00, 50, d, 4000 + d.toInt())[ScaleStatus.red], runs);
    });
  }

  test('adds 100 g, d = 20 → 100% RED', () {
    expect(simulate(1.00, 100, 20, 5020)[ScaleStatus.red], runs);
  });
}
