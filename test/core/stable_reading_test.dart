// Testing.md §4.3 — voting across the last 7 frame readings (PRD §6.2.3).
import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/stable_reading.dart';

StableReadingVoter feed(List<double?> readings) {
  final v = StableReadingVoter();
  readings.forEach(v.add);
  return v;
}

void main() {
  test('1100 × 7 → 1100', () {
    expect(feed(List.filled(7, 1100)).stableValue, 1100);
  });

  test('1100 × 5, 1180 × 2 → 1100', () {
    expect(feed([1100, 1180, 1100, 1100, 1180, 1100, 1100]).stableValue, 1100);
  });

  test('1100 × 4, 1180 × 3 → none', () {
    expect(
      feed([1100, 1180, 1100, 1180, 1100, 1180, 1100]).stableValue,
      isNull,
    );
  });

  test('1100 × 6, unreadable × 1 → 1100', () {
    expect(feed([1100, 1100, null, 1100, 1100, 1100, 1100]).stableValue, 1100);
  });

  test('fewer than 5 frames is never stable', () {
    expect(feed([1100, 1100, 1100, 1100]).stableValue, isNull);
  });

  test('only the last 7 frames count', () {
    final v = feed([...List.filled(7, 900.0), ...List.filled(5, 1100.0)]);
    expect(v.stableValue, 1100);
  });

  test('state text for the debug overlay', () {
    final v = feed([1100, 1100, 1180, 1100]);
    expect(v.bestCount, 3);
    expect(v.frameCount, 4);
    expect(v.describe(), '3 of 7 agree (1100)');
  });

  test('reset clears the window', () {
    final v = feed(List.filled(7, 1100));
    v.reset();
    expect(v.stableValue, isNull);
    expect(v.frameCount, 0);
  });
}
