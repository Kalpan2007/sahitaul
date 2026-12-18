// TESTING.md §3.6 — Trust Map label rule (PRD §9.4).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/trust_map_rules.dart';

import 'fixture_utils.dart';

const fixturePath = 'test/fixtures/trust_label_cases.json';

ShopStats stats(int users, int green, int yellow, int red, int redUsers) =>
    ShopStats(
      distinctUsers: users,
      green: green,
      yellow: yellow,
      red: red,
      redUsers: redUsers,
    );

void main() {
  group('promises from TESTING §3.6 (hand-written)', () {
    test('4 users, all green → NOT_ENOUGH', () {
      expect(trustLabel(stats(4, 12, 0, 0, 0)), TrustLabel.notEnough);
    });
    test('one person, many reds → MIXED', () {
      // 5 users, but every confirmed RED comes from one person.
      expect(trustLabel(stats(5, 4, 0, 20, 1)), TrustLabel.mixed);
    });
    test('one red user among many greens → PASSING', () {
      expect(trustLabel(stats(8, 18, 0, 1, 1)), TrustLabel.passing);
    });
    test('3 red users, under 30% red → MIXED', () {
      // decided = 14, red × 10 = 30 < 14 × 3 = 42.
      expect(trustLabel(stats(9, 11, 0, 3, 3)), TrustLabel.mixed);
    });
    test('3 red users, exactly 30% red → DIFFERENCES', () {
      // decided = 10, red × 10 = 30 = 10 × 3.
      expect(trustLabel(stats(6, 7, 0, 3, 3)), TrustLabel.differences);
    });
    test('exactly 90% green, one red user → PASSING', () {
      expect(trustLabel(stats(6, 9, 0, 1, 1)), TrustLabel.passing);
    });
    test('just under 90% green → MIXED', () {
      expect(trustLabel(stats(6, 8, 0, 1, 1)), TrustLabel.mixed);
    });
    test('only yellows → MIXED', () {
      expect(trustLabel(stats(7, 0, 9, 0, 0)), TrustLabel.mixed);
    });
    test('green ≥ 5 is needed for PASSING', () {
      expect(trustLabel(stats(5, 4, 0, 0, 0)), TrustLabel.mixed);
      expect(trustLabel(stats(5, 5, 0, 0, 0)), TrustLabel.passing);
    });
    test('two red users block PASSING', () {
      expect(trustLabel(stats(10, 40, 0, 2, 2)), TrustLabel.mixed);
    });
    test('yellows do not count against PASSING', () {
      expect(trustLabel(stats(6, 9, 30, 0, 0)), TrustLabel.passing);
    });
  });

  test('label texts and the passed line', () {
    expect(TrustLabel.passing.text, 'Passed customer checks');
    expect(TrustLabel.mixed.text, 'Mixed results');
    expect(TrustLabel.differences.text, 'Recent checks found differences');
    expect(TrustLabel.notEnough.text, 'Not enough checks yet');
    expect(passedText(stats(6, 9, 2, 1, 1)), '9 of 12 checks passed');
    for (final l in TrustLabel.values) {
      expect(TrustLabel.fromCode(l.code), l);
      final lower = l.text.toLowerCase();
      for (final banned in ['fraud', 'cheat', 'dishonest']) {
        expect(lower.contains(banned), isFalse);
      }
    }
  });

  test('the label rule uses whole-number maths only (no division)', () {
    final src = File('lib/core/trust_map_rules.dart').readAsStringSync();
    final start = src.indexOf('TrustLabel trustLabel(');
    expect(start, greaterThanOrEqualTo(0));
    final end = src.indexOf('\n}\n', start);
    final body = src.substring(start, end);
    expect(body.contains('/'), isFalse, reason: 'no division in trustLabel');
    expect(body.contains('double'), isFalse, reason: 'ints only');
    expect(body.contains('.0'), isFalse, reason: 'no decimal literals');
  });

  final file = File(fixturePath);
  if (!file.existsSync()) {
    test(
      'trust label golden cases',
      () {},
      skip: '$fixturePath is missing (AUDIT.md E4)',
    );
    return;
  }
  final cases = fixtureCases(jsonDecode(file.readAsStringSync()));
  for (final (i, c) in cases.indexed) {
    final name = (c['name'] ?? c['id'] ?? 'case $i').toString();
    test('fixture: $name', () {
      final input = c.containsKey('input') ? asMap(c['input']) : c;
      final expected = c.containsKey('expected') ? asMap(c['expected']) : c;
      int n(List<String> keys) => (valueAt(input, keys) as num).toInt();
      final s = ShopStats(
        distinctUsers: n(['distinctUsers', 'distinct_users', 'users']),
        green: n(['green']),
        yellow: n(['yellow']),
        red: n(['red']),
        redUsers: n(['redUsers', 'red_users']),
      );
      expect(trustLabel(s).code, valueAt(expected, ['label']));
      final passed = valueAt(expected, ['passedText', 'passed_text']);
      if (passed != null) expect(passedText(s), passed);
    });
  }
}
