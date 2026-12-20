// TESTING §4.2 synthetic targets: exact value ≥ 98%, confidently wrong
// ≤ 2%. Prints every miss. Pure Dart (no Flutter) so it runs anywhere.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/vision/reader/display_reader.dart';

import 'synth_display.dart';

class Score {
  int n = 0, right = 0, confidentWrong = 0, unsure = 0;
  final misses = <String>[];
  Duration slowest = Duration.zero;
  Duration total = Duration.zero;
}

Score runSet(int seed, int count, {bool hard = false, List<double>? tilts}) {
  final r = math.Random(seed);
  final s = Score();
  for (var i = 0; i < count; i++) {
    final (text, kg) = randomReading(r);
    final d = renderDisplay(
      text,
      kg,
      r,
      hard: hard,
      tiltDegrees: tilts?[i % tilts.length],
    );
    final got = readDisplay(d.image);
    s.n++;
    if (got.elapsed > s.slowest) s.slowest = got.elapsed;
    s.total += got.elapsed;
    if (got.grams != null && (got.grams! - d.grams).abs() < 0.05) {
      s.right++;
      continue;
    }
    if (got.grams != null) {
      s.confidentWrong++;
    } else {
      s.unsure++;
    }
    s.misses.add(
      '#$i ${d.text.padLeft(7)} → ${(got.text ?? '-').padLeft(7)} '
      'conf=${got.minConfidence.toStringAsFixed(2)} '
      '${got.grams == null ? 'unsure' : 'WRONG'} '
      '(${got.note ?? ''}) [${d.style} ${d.image.width}x${d.image.height}]',
    );
  }
  return s;
}

void report(String name, Score s) {
  // ignore: avoid_print
  print(
    '$name: ${s.right}/${s.n} right '
    '(${(100 * s.right / s.n).toStringAsFixed(1)}%), '
    '${s.confidentWrong} confidently wrong, ${s.unsure} unsure, '
    'average ${s.total.inMicroseconds ~/ s.n ~/ 1000} ms, '
    'slowest ${s.slowest.inMilliseconds} ms',
  );
  for (final m in s.misses) {
    // ignore: avoid_print
    print('  $m');
  }
}

void main() {
  test('synthetic displays: at least 98% exact', () {
    final s = runSet(2026, 400);
    report('synthetic', s);
    expect(s.right / s.n, greaterThanOrEqualTo(0.98));
    expect(s.confidentWrong / s.n, lessThanOrEqualTo(0.02));
  });

  test('hard synthetic displays: wrong answers are flagged unsure', () {
    final s = runSet(7, 200, hard: true);
    report('hard synthetic', s);
    expect(s.confidentWrong / s.n, lessThanOrEqualTo(0.02));
  });

  // A phone held at an angle to the display, like the reported photo of a
  // balance with its digits sloping about 15°.
  test('tilted displays up to 15°: read, never confidently wrong', () {
    final s = runSet(15, 240, tilts: const [8, -8, 10, -10, 12, -12, 15, -15]);
    report('tilted synthetic', s);
    expect(s.right / s.n, greaterThanOrEqualTo(0.9));
    expect(s.confidentWrong / s.n, lessThanOrEqualTo(0.02));
  });

  // A display never shows a leading zero ("0520"). Seeing one means the
  // decimal point was missed: "0.520" read as 520 g would be 1000× wrong.
  test('a leading zero gives no value (decimal point missed)', () {
    final r = math.Random(5);
    for (final text in ['0520', '00', '0050', '01']) {
      final d = renderDisplay(text, false, r);
      final got = readDisplay(d.image);
      expect(got.grams, isNull, reason: 'read ${got.text} from $text');
    }
    final zero = renderDisplay('0', false, r);
    expect(readDisplay(zero.image).grams, 0);
  });

  test('known readings', () {
    final r = math.Random(1);
    for (final (text, kg) in [
      ('1.100', true),
      ('0.230', true),
      ('12.345', true),
      ('1100', false),
      ('210', false),
      ('8', false),
      ('1111', false),
      ('7.007', true),
    ]) {
      final d = renderDisplay(text, kg, r);
      final got = readDisplay(d.image);
      expect(got.text, text, reason: '${d.style} note=${got.note}');
      expect(got.grams, closeTo(d.grams, 0.05));
    }
  });

  // The display's own format says its unit: 3 decimals is kg, no decimal
  // point is grams. Other formats are not guessed at.
  test('the unit comes from the display format', () {
    final r = math.Random(3);
    expect(readDisplay(renderDisplay('1.100', true, r).image).grams, 1100);
    expect(readDisplay(renderDisplay('0.520', true, r).image).grams, 520);
    expect(readDisplay(renderDisplay('520', false, r).image).grams, 520);
    for (final text in ['52.8', '1.10', '12.5']) {
      final got = readDisplay(renderDisplay(text, false, r).image);
      expect(got.grams, isNull, reason: 'read ${got.text} from $text');
    }
  });

  test('blank image is unreadable', () {
    final r = math.Random(4);
    final d = renderDisplay('8', false, r);
    d.image.pixels.fillRange(0, d.image.pixels.length, 128);
    final got = readDisplay(d.image);
    expect(got.grams, isNull);
  });
}
