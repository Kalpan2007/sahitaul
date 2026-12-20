// Reads one seven-segment digit from a binary image by checking which of
// the seven segments have ink. Deterministic, gives a confidence score.

import 'dart:math' as math;

import 'gray_ops.dart';

/// Segment order: a (top), b (top right), c (bottom right), d (bottom),
/// e (bottom left), f (top left), g (middle).
const _patterns = <String, List<String>>{
  '0': ['1111110'],
  '1': ['0110000'],
  '2': ['1101101'],
  '3': ['1111001'],
  '4': ['0110011'],
  '5': ['1011011'],
  '6': ['1011111', '0011111'],
  '7': ['1110000', '1110010'],
  '8': ['1111111'],
  '9': ['1111011', '1110011'],
};

class DigitDecode {
  const DigitDecode(this.char, this.confidence, this.segments);

  /// '0'–'9', or null when no digit pattern fits.
  final String? char;

  /// 0–1. Below 0.8 the digit is treated as unsure (PRD §6.2.5).
  final double confidence;

  /// How much ink each segment region holds, 0–1, in a b c d e f g order.
  final List<double> segments;
}

/// Box of one digit: [left], [top] and size in pixels of [img].
DigitDecode decodeDigit(
  BinaryImage img, {
  required double left,
  required double top,
  required double width,
  required double height,
}) {
  double horizontal(double v0, double v1) {
    // Fraction of columns across the middle of the digit that have ink
    // somewhere in rows v0..v1.
    final x0 = left + width * 0.38;
    final x1 = left + width * 0.62;
    final y0 = (top + height * v0).floor();
    final y1 = (top + height * v1).ceil();
    var hits = 0;
    var n = 0;
    for (var x = x0.floor(); x <= x1.ceil(); x++) {
      n++;
      for (var y = y0; y <= y1; y++) {
        if (img.atSafe(x, y) == 1) {
          hits++;
          break;
        }
      }
    }
    return n == 0 ? 0 : hits / n;
  }

  double vertical(double u0, double u1, double v0, double v1) {
    // Fraction of rows in v0..v1 that have ink somewhere in columns u0..u1.
    final x0 = (left + width * u0).floor();
    final x1 = (left + width * u1).ceil();
    final y0 = (top + height * v0).round();
    final y1 = (top + height * v1).round();
    var hits = 0;
    var n = 0;
    for (var y = y0; y <= y1; y++) {
      n++;
      for (var x = x0; x <= x1; x++) {
        if (img.atSafe(x, y) == 1) {
          hits++;
          break;
        }
      }
    }
    return n == 0 ? 0 : hits / n;
  }

  final s = <double>[
    horizontal(-0.04, 0.18), // a
    vertical(0.68, 1.04, 0.22, 0.38), // b
    vertical(0.68, 1.04, 0.62, 0.78), // c
    horizontal(0.82, 1.04), // d
    vertical(-0.04, 0.32, 0.62, 0.78), // e
    vertical(-0.04, 0.32, 0.22, 0.38), // f
    horizontal(0.40, 0.60), // g
  ];

  // The two counters (holes of an "8") never have ink in any digit. A
  // solid blob lights every segment test, so this keeps it from reading
  // as a confident "8".
  double fill(double u0, double u1, double v0, double v1) {
    final x0 = (left + width * u0).round();
    final x1 = (left + width * u1).round();
    final y0 = (top + height * v0).round();
    final y1 = (top + height * v1).round();
    var ink = 0;
    var n = 0;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        n++;
        ink += img.atSafe(x, y);
      }
    }
    return n == 0 ? 0 : ink / n;
  }

  final holes = math.max(
    fill(0.38, 0.62, 0.24, 0.34),
    fill(0.38, 0.62, 0.66, 0.76),
  );
  final holeAgree = 1 - holes;

  String? best;
  var bestAgree = -1.0;
  var bestCost = double.infinity;
  for (final entry in _patterns.entries) {
    for (final p in entry.value) {
      var minAgree = holeAgree;
      var cost = holes;
      for (var i = 0; i < 7; i++) {
        final on = p.codeUnitAt(i) == 0x31;
        final agree = on ? s[i] : 1 - s[i];
        minAgree = math.min(minAgree, agree);
        cost += 1 - agree;
      }
      if (minAgree > bestAgree || (minAgree == bestAgree && cost < bestCost)) {
        bestAgree = minAgree;
        bestCost = cost;
        best = entry.key;
      }
    }
  }
  final confidence = ((bestAgree - 0.35) / 0.45).clamp(0.0, 1.0);
  if (bestAgree < 0.5) return DigitDecode(null, confidence, s);
  return DigitDecode(best, confidence, s);
}
