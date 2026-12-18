// TESTING.md §3.1 — golden cases from tool/reference_scale_check.py.
//
// The fixture file is not in the repository yet (see AUDIT.md E4). Until the
// team adds it, this test is skipped with that reason (TESTING.md §1.5).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/scale_check.dart';

import 'fixture_utils.dart';

const fixturePath = 'test/fixtures/golden_scale_cases.json';

void main() {
  final file = File(fixturePath);
  if (!file.existsSync()) {
    test(
      'golden scale cases',
      () {},
      skip: '$fixturePath is missing (AUDIT.md E4)',
    );
    return;
  }

  final cases = fixtureCases(jsonDecode(file.readAsStringSync()));
  test('fixture has the 13 cases PRD §4.9 promises', () {
    expect(cases.length, greaterThanOrEqualTo(13));
  });

  for (final (index, c) in cases.indexed) {
    final name = (c['name'] ?? c['id'] ?? 'case $index').toString();
    test(name, () {
      final input = asMap(c['input']);
      final expected = asMap(c['expected']);
      final r = scaleCheck(
        ScaleCheckInput(
          phoneWeight: numAt(input, ['P', 'p', 'phoneWeight', 'phone_weight'])!,
          step: numAt(input, ['d', 'step', 'stepGrams', 'step_g'])!,
          readingA: numAt(input, ['A', 'a', 'readingA'])!,
          readingG: numAt(input, ['G', 'g', 'readingG'])!,
          readingT: numAt(input, ['T', 't', 'readingT'])!,
          ratePerKg: numAt(input, ['ratePerKg', 'rate_per_kg', 'rate']),
        ),
      );

      expect(r.error?.code, valueAt(expected, ['error']), reason: 'error');
      expect(r.status?.code, valueAt(expected, ['status']), reason: 'status');
      final lsw = valueAt(expected, ['largeStepWarning', 'large_step_warning']);
      if (lsw != null) expect(r.largeStepWarning, lsw, reason: 'large step');

      expectClose(r.k, valueAt(expected, ['k']), 0.0001, 'k');
      expectClose(r.b, valueAt(expected, ['b']), 0.01, 'b');
      expectClose(
        r.estimatedRealWeight,
        valueAt(expected, [
          'estimatedRealWeight',
          'estimated_real_weight',
          'W',
        ]),
        0.01,
        'estimatedRealWeight',
      );
      expectClose(
        r.overchargeRupees,
        valueAt(expected, ['overchargeRupees', 'overcharge_rupees']),
        0.01,
        'overchargeRupees',
      );
    });
  }
}
