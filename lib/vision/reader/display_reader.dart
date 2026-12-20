// Reads the number on a seven-segment scale display from a grayscale crop
// of the guide box. Pure Dart: runs in a background isolate on the phone
// and in unit tests on still images.
//
// Steps (PRD §6.2): shrink → contrast stretch → adaptive threshold (both
// LED and LCD polarity) → drop noise and the display frame → find the row
// band of the digits → find decimal points → for each slant, split into
// digit boxes → decode each digit → keep the best → parse the number.
//
// It prefers "unreadable" to a wrong number: anything doubtful (unsure
// digit, missing digit, digits touching the frame, wrong number of
// decimals, a leading zero) gives no value, and the user types it instead.
//
// A display seen at an angle is tilted in the picture, and read upright it
// can lose digits at its ends ("29977" read as "299"). So the tilt is
// measured first (estimateTilt) and a tilted image is turned level before
// it is read.

import 'dart:math' as math;
import 'dart:typed_data';

import '../digit_reader.dart';
import 'gray_ops.dart';
import 'seven_segment.dart';

/// Digits whose score is below this are "unsure" (PRD §6.2.5).
const minDigitConfidence = 0.68;

/// Optional ML classifier for a centered 64x64 grayscale/binary digit patch.
typedef DigitClassifier = ({String char, double confidence})? Function(
  Float32List patch64x64,
);

/// kg displays show 3 decimals (PRD §6.2.4). The display's format gives
/// its unit: 3 decimals is kg, no decimal point is grams.
const kgDecimals = 3;

const _workHeight = 120;
// Smallest slant first: ties keep the most upright reading.
const _shears = [0.0, 0.1, -0.1, 0.2, -0.2, 0.3, -0.3];

/// Tilts smaller than this are read as they are.
const _minTiltDegrees = 3;

FrameReading readDisplay(GrayImage crop, {DigitClassifier? mlClassifier}) {
  final watch = Stopwatch()..start();
  final small = shrinkToHeight(crop, _workHeight);
  final tilt = estimateTilt(small);
  final level = tilt.abs() < _minTiltDegrees
      ? small
      : rotate(small, tilt.toDouble());
  return _readLevel(level, watch, mlClassifier: mlClassifier);
}

FrameReading _readLevel(
  GrayImage small,
  Stopwatch watch, {
  DigitClassifier? mlClassifier,
}) {
  final (img, spread) = stretchContrast(small);
  if (spread < 24) {
    return FrameReading.unreadable(
      'too little contrast',
      elapsed: watch.elapsed,
    );
  }

  _Candidate? best;
  BinaryImage? bestBinary;
  final window = math.max(15, (img.height * 0.6).round());
  final maxFrameW = (img.width * 0.6).round();
  final maxFrameH = (img.height * 0.9).round();
  for (final polarity in const [1, -1]) {
    var bin = adaptiveThreshold(img, polarity: polarity, window: window);
    // A dark bezel or case sets the contrast and hides dim digits next to
    // it: paint it out and threshold again.
    final frame = frameBlobs(bin, maxWidth: maxFrameW, maxHeight: maxFrameH);
    if (frame.isNotEmpty) {
      final (clean, _) = stretchContrast(paintOut(img, frame, 2));
      bin = adaptiveThreshold(clean, polarity: polarity, window: window);
    }
    final framePixelsInside = removeNoiseAndFrame(
      bin,
      minArea: math.max(3, (img.width * img.height * 0.0003).round()),
      maxFrameWidth: maxFrameW,
      maxFrameHeight: maxFrameH,
    );
    final shown = bin.copy();
    final c = _readBinary(bin);
    if (c == null) continue;
    if (framePixelsInside > img.width * img.height * 0.025) {
      c.problem ??= 'digits touch the display frame';
    }
    if (best == null || c.betterThan(best)) {
      best = c;
      bestBinary = shown;
    }
  }

  if (best == null || best.digits.isEmpty) {
    return FrameReading.unreadable(
      'no digits found',
      processed: bestBinary?.toGray(),
      elapsed: watch.elapsed,
    );
  }
  if (mlClassifier != null && best.shearedImg != null) {
    _refineWithMl(best, mlClassifier);
  }
  final processed = bestBinary!.toGray();
  final boxes = best.boxes;
  if (best.digits.any((d) => d.char == null)) {
    return FrameReading(
      text: null,
      grams: null,
      minConfidence: best.minConfidence,
      processed: processed,
      digitBoxes: boxes,
      note: 'a digit did not match: ${best.textWithUnknown}',
      elapsed: watch.elapsed,
    );
  }

  final text = best.text;
  var problem = best.problem;
  double? grams;
  if (problem == null) {
    if (text.length > 1 && text[0] == '0' && text[1] != '.') {
      // Displays never show "0520": the decimal point was missed.
      problem = 'leading zero: decimal point missed';
    } else if (best.digits.length > 6) {
      problem = 'too many digits';
    } else if (text.contains('.')) {
      final dot = text.indexOf('.');
      final decimals = text.length - dot - 1;
      if (decimals != kgDecimals && decimals != 2) {
        problem = 'unknown format: a kg display shows $kgDecimals decimals';
      } else {
        final kg = double.tryParse(text);
        if (kg == null) {
          problem = 'could not parse $text';
        } else {
          grams = (kg * 1000 * 10).round() / 10;
        }
      }
    } else {
      grams = double.tryParse(text);
    }
  }

  final unsure = best.minConfidence < minDigitConfidence;
  return FrameReading(
    text: text,
    grams: problem == null && !unsure ? grams : null,
    minConfidence: best.minConfidence,
    processed: processed,
    digitBoxes: boxes,
    note: problem ?? (unsure ? 'unsure digit' : null),
    elapsed: watch.elapsed,
  );
}

class _Digit {
  _Digit(this.char, this.confidence);
  final String? char;
  final double confidence;
}

class _Candidate {
  _Candidate(
    this.digits,
    this.pointAfter,
    this.boxes, {
    this.problem,
    this.inkWidth = 0,
    this.shearedImg,
    this.digitRects = const [],
  });

  /// Total width of the digits' ink. The right slant makes it smallest.
  final int inkWidth;

  final List<_Digit> digits;

  /// Index of the digit the decimal point follows, or null.
  final int? pointAfter;
  final List<(int, int, int, int)> boxes;
  final BinaryImage? shearedImg;
  final List<(double, double, double, double)> digitRects;
  String? problem;

  double get minConfidence =>
      digits.isEmpty ? 0 : digits.map((d) => d.confidence).reduce(math.min);

  double get meanConfidence => digits.isEmpty
      ? 0
      : digits.map((d) => d.confidence).reduce((a, b) => a + b) / digits.length;

  String _join(String Function(_Digit) f) {
    final sb = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      sb.write(f(digits[i]));
      if (pointAfter == i && i < digits.length - 1) sb.write('.');
    }
    return sb.toString();
  }

  String get text => _join((d) => d.char!);
  String get textWithUnknown => _join((d) => d.char ?? '?');

  bool betterThan(_Candidate o) {
    final allKnown = digits.every((d) => d.char != null);
    final oAllKnown = o.digits.every((d) => d.char != null);
    if (allKnown != oAllKnown) return allKnown;
    // A 2+ digit reading is far less likely to be a single-bar bezel artifact.
    final multi = digits.length >= 2;
    final oMulti = o.digits.length >= 2;
    if (multi != oMulti) return multi;
    if ((minConfidence - o.minConfidence).abs() > 1e-9) {
      return minConfidence > o.minConfidence;
    }
    if ((meanConfidence - o.meanConfidence).abs() > 1e-9) {
      return meanConfidence > o.meanConfidence;
    }
    return digits.length > o.digits.length;
  }

  /// Choosing between slants of the same image: clearly higher confidence
  /// wins; otherwise the slant that makes the digits narrowest (upright).
  bool betterSlantThan(_Candidate o) {
    final allKnown = digits.every((d) => d.char != null);
    final oAllKnown = o.digits.every((d) => d.char != null);
    if (allKnown != oAllKnown) return allKnown;
    if ((minConfidence - o.minConfidence).abs() > 0.15) {
      return minConfidence > o.minConfidence;
    }
    if (digits.length == o.digits.length && inkWidth != o.inkWidth) {
      return inkWidth < o.inkWidth;
    }
    return betterThan(o);
  }
}

/// Finds the row band holding the digits: the run of inked rows with the
/// most ink. Returns (top, bottom) inclusive, or null.
(int, int)? _findBand(BinaryImage b) {
  final rows = List<int>.filled(b.height, 0);
  var maxRow = 0;
  for (var y = 0; y < b.height; y++) {
    var n = 0;
    for (var x = 0; x < b.width; x++) {
      n += b.bits[y * b.width + x];
    }
    rows[y] = n;
    maxRow = math.max(maxRow, n);
  }
  if (maxRow == 0) return null;
  final active = math.max(1, (maxRow * 0.04).round());
  final maxGap = math.max(2, (b.height * 0.04).round());

  (int, int)? bestRun;
  var bestInk = 0;
  var y = 0;
  while (y < b.height) {
    if (rows[y] < active) {
      y++;
      continue;
    }
    final start = y;
    var end = y;
    var ink = 0;
    var gap = 0;
    while (y < b.height && gap <= maxGap) {
      if (rows[y] >= active) {
        end = y;
        gap = 0;
      } else {
        gap++;
      }
      ink += rows[y];
      y++;
    }
    if (ink > bestInk) {
      bestInk = ink;
      bestRun = (start, end);
    }
  }
  return bestRun;
}

/// A decimal point: a small, solid, roughly square blob at the bottom of
/// the band with nothing just above it. Returns its centre.
List<(double, double)> _takePoints(BinaryImage b, int top, int bottom) {
  final bandH = bottom - top + 1;
  final points = <(double, double)>[];
  for (final blob in findBlobs(b)) {
    if (blob.minY < top || blob.maxY > bottom + 3) continue;
    final bw = blob.width;
    final bh = blob.height;
    if (bw < 2 || bh < 2) {
      continue;
    }
    if (bw > bandH * 0.3 || bh > bandH * 0.3) continue;
    final aspect = bw / bh;
    if (aspect < 0.45 || aspect > 2.2) continue;
    if (blob.area < bw * bh * 0.45) continue;
    if (blob.maxY < bottom - bandH * 0.28) continue;
    points.add((blob.centreX, blob.centreY));
    erase(b, blob);
  }
  return points;
}

_Candidate? _readBinary(BinaryImage b) {
  final band = _findBand(b);
  if (band == null) return null;
  final (top, bottom) = band;
  final bandH = bottom - top + 1;
  if (bandH < 10 || bandH < b.height * 0.15) return null;

  // Possible points are erased only from the copy used to split digits;
  // digits are still decoded from the full image, so a broken-off piece of
  // a segment that looked like a point does not damage its digit.
  final forSplit = b.copy();
  final points = _takePoints(forSplit, top, bottom);

  _Candidate? best;
  for (final shear in _shears) {
    final c = _readSheared(b, forSplit, top, bottom, shear, points);
    if (c != null && (best == null || c.betterSlantThan(best))) best = c;
  }
  return best;
}

int _shift(double shear, int h, int pad, num yInBand) =>
    pad - (shear * ((h - 1) / 2 - yInBand)).round();

/// Copies the band into a new image with each row shifted so that a digit
/// slanted by [shear] (x shift per row going up) becomes upright.
BinaryImage _deskew(BinaryImage b, int top, int bottom, double shear) {
  final h = bottom - top + 1;
  final pad = (shear.abs() * h).ceil() + 1;
  final w = b.width + 2 * pad;
  final out = BinaryImage.empty(w, h);
  for (var y = 0; y < h; y++) {
    final shift = _shift(shear, h, pad, y);
    final src = (top + y) * b.width;
    final dst = y * w;
    for (var x = 0; x < b.width; x++) {
      if (b.bits[src + x] == 1) out.bits[dst + x + shift] = 1;
    }
  }
  return out;
}

class _Run {
  _Run(this.left, this.right);
  int left;
  int right;
  int top = 0;
  int bottom = 0;
  int get width => right - left + 1;
  int get extent => bottom - top + 1;
}

_Candidate? _readSheared(
  BinaryImage src,
  BinaryImage forSplit,
  int top,
  int bottom,
  double shear,
  List<(double, double)> pointsInSrc,
) {
  final img = _deskew(src, top, bottom, shear);
  final split0 = _deskew(forSplit, top, bottom, shear);
  final h = img.height;
  final w = img.width;
  final pad = (shear.abs() * h).ceil() + 1;
  final cols = Int32List(w);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      cols[x] += split0.bits[y * w + x];
    }
  }

  // Column runs, merging small gaps between segments of one digit.
  final mergeGap = math.max(1, (h * 0.06).round());
  final runs = <_Run>[];
  var x = 0;
  while (x < w) {
    if (cols[x] == 0) {
      x++;
      continue;
    }
    final run = _Run(x, x);
    var gap = 0;
    while (x < w && gap <= mergeGap) {
      if (cols[x] > 0) {
        run.right = x;
        gap = 0;
      } else {
        gap++;
      }
      x++;
    }
    runs.add(run);
  }
  if (runs.isEmpty) return null;
  for (final r in runs) {
    _measure(split0, r);
  }

  final tallMin = h * 0.6;
  // If a tall narrow bar (e.g. right leg of '4') sits immediately right of a
  // half-height run (left leg + middle bar of '4'), merge only if the combined
  // width stays within a single digit's width (never merge wide glare blobs).
  final mergedRuns = <_Run>[];
  for (var i = 0; i < runs.length; i++) {
    final cur = runs[i];
    if (i + 1 < runs.length) {
      final nxt = runs[i + 1];
      final gap = nxt.left - cur.right;
      if (cur.extent >= h * 0.35 &&
          cur.extent < tallMin &&
          nxt.extent >= tallMin &&
          nxt.width < h * 0.28 &&
          gap <= math.max(2, (h * 0.10).round()) &&
          (cur.width + gap + nxt.width) <= h * 0.62) {
        final combined = _Run(cur.left, nxt.right)
          ..top = math.min(cur.top, nxt.top)
          ..bottom = math.max(cur.bottom, nxt.bottom);
        mergedRuns.add(combined);
        i++;
        continue;
      }
    }
    mergedRuns.add(cur);
  }
  var digitRuns = mergedRuns.where((r) => r.extent >= tallMin).toList();
  if (digitRuns.isEmpty) return null;

  // Typical digit width from the wider digits ("1" is narrow).
  final wide = digitRuns.where((r) => r.width >= h * 0.3).toList()
    ..sort((a, b) => a.width.compareTo(b.width));
  final digitW = wide.isEmpty
      ? h * 0.55
      : wide[wide.length ~/ 2].width.toDouble().clamp(h * 0.3, h * 0.9);

  // Runs much wider than one digit hold two or more digits that touch.
  final split = <_Run>[];
  for (final r in digitRuns) {
    if (r.width > digitW * 1.6) {
      final k = math.max(2, (r.width / (digitW * 1.15)).round());
      split.addAll(_splitRun(cols, r, k, digitW));
    } else {
      split.add(r);
    }
  }
  digitRuns = split..sort((a, b) => a.left.compareTo(b.left));
  for (final r in digitRuns) {
    _measure(split0, r);
  }
  if (digitRuns.length >= 2) {
    final maxExtent = digitRuns.map((r) => r.extent).reduce(math.max);
    final bottoms = [for (final r in digitRuns) r.bottom]..sort();
    final medBottom = bottoms[bottoms.length ~/ 2];
    final filtered = digitRuns
        .where(
          (r) =>
              r.extent >= maxExtent * 0.65 &&
              (r.bottom - medBottom).abs() <= maxExtent * 0.25,
        )
        .toList();
    if (filtered.isNotEmpty) {
      digitRuns = filtered;
    }
  }
  if (digitRuns.length > 8) return null;

  final digits = <_Digit>[];
  final boxes = <(int, int, int, int)>[];
  final digitRects = <(double, double, double, double)>[];
  final lefts = <double>[];
  for (final r in digitRuns) {
    final dTop = r.top.toDouble();
    final dH = (r.bottom - r.top + 1).toDouble();

    (String?, double) classifyBox(double bLeft, double bWidth) {
      final d = decodeDigit(img, left: bLeft, top: dTop, width: bWidth, height: dH);
      return (d.char, d.confidence);
    }

    double left;
    double width;
    String? char;
    double conf;

    if (r.width > digitW * 1.22) {
      width = digitW;
      final maxLeft = r.right + 1 - width;
      final step = math.max(1.0, (maxLeft - r.left) / 6.0);
      left = maxLeft;
      (char, conf) = classifyBox(left, width);
      for (var candL = r.left.toDouble(); candL <= maxLeft + 0.5; candL += step) {
        final l = candL.clamp(r.left.toDouble(), maxLeft);
        final (cChar, cConf) = classifyBox(l, width);
        if (cChar != null && (char == null || cConf > conf)) {
          char = cChar;
          conf = cConf;
          left = l;
        }
      }
    } else {
      width = math.max(r.width.toDouble(), digitW);
      left = r.right + 1 - width;
      (char, conf) = classifyBox(left, width);
    }

    digits.add(_Digit(char, conf));
    digitRects.add((left, dTop, width, dH));
    lefts.add(left);
    final midShift = _shift(shear, h, pad, (r.top + r.bottom) / 2);
    boxes.add((
      (left - midShift).round().clamp(0, src.width - 1),
      top + r.top,
      width.round(),
      dH.round(),
    ));
  }

  String? problem;
  // Evenly spaced digits: a wide gap means a digit was lost.
  if (digitRuns.length >= 2) {
    final rights = [for (final r in digitRuns) r.right.toDouble()];
    final gaps = [
      for (var i = 1; i < rights.length; i++) rights[i] - rights[i - 1],
    ]..sort();
    final pitch = gaps[(gaps.length - 1) ~/ 2];
    final tooWide = gaps.length >= 2
        ? gaps.last > pitch * 1.7
        : gaps.last > digitW * 2.4;
    if (tooWide) problem = 'a digit may be missing';
  }
  // Sizeable ink next to the number that is not a digit: a faint or
  // broken digit. Better unreadable than a number with a digit missing.
  final first = digitRuns.first.left;
  final last = digitRuns.last.right;
  final reach = digitW * 1.6;
  for (final r in runs) {
    if (r.extent >= tallMin || r.extent < h * 0.58) continue;
    final nearLeft = r.right < first && first - r.right <= reach;
    final nearRight = r.left > last && r.left - last <= reach;
    if (nearLeft || nearRight) problem ??= 'part of the display is unclear';
  }

  // Reject single-digit '1' edge artifacts near the left/right border.
  if (digitRuns.length == 1 && digits[0].char == '1') {
    final b = boxes[0];
    if (b.$1 < src.width * 0.15 || b.$1 + b.$3 > src.width * 0.85) {
      problem ??= 'edge line';
    }
  }

  // A digit cut off by the edge of the picture.
  for (final b in boxes) {
    if (b.$1 <= 0 || b.$1 + b.$3 >= src.width - 1) {
      problem ??= 'display is cut off at the edge';
    }
  }

  // Decimal point: after the last digit to its left.
  int? pointAfter;
  var pointCount = 0;
  for (final (px, py) in pointsInSrc) {
    final sx = px + _shift(shear, h, pad, py - top);
    var after = -1;
    var inside = false;
    for (var i = 0; i < digitRuns.length; i++) {
      final r = digitRuns[i];
      if ((r.left + r.right) / 2 < sx) after = i;
      if (sx > r.left + 1 && sx < r.right - 1) inside = true;
    }
    if (!inside && after >= 0 && after < digitRuns.length - 1) {
      pointCount++;
      pointAfter = after;
    }
  }
  if (pointCount > 1) problem ??= 'more than one decimal point';
  final inkWidth = digitRuns.fold<int>(0, (a, r) => a + r.width);
  return _Candidate(
    digits,
    pointAfter,
    boxes,
    problem: problem,
    inkWidth: inkWidth,
    shearedImg: img,
    digitRects: digitRects,
  );
}

void _refineWithMl(_Candidate c, DigitClassifier mlClassifier) {
  final img = c.shearedImg;
  if (img == null) return;
  for (var i = 0; i < c.digits.length && i < c.digitRects.length; i++) {
    final (l, t, w, h) = c.digitRects[i];
    final patch = _extractDigitPatch64(img, l, t, w, h);
    final ml = mlClassifier(patch);
    if (ml != null && ml.char != '.' && ml.confidence >= 0.80) {
      final cur = c.digits[i];
      if (cur.char == ml.char) {
        c.digits[i] = _Digit(cur.char, math.max(cur.confidence, ml.confidence));
      } else if (cur.char == null || cur.confidence < 0.78 || ml.confidence >= 0.94) {
        c.digits[i] = _Digit(ml.char, ml.confidence);
      }
    }
  }
}

void _measure(BinaryImage img, _Run r) {
  var t = img.height;
  var b = -1;
  for (var y = 0; y < img.height; y++) {
    for (var x = r.left; x <= r.right; x++) {
      if (img.bits[y * img.width + x] == 1) {
        if (y < t) t = y;
        if (y > b) b = y;
        break;
      }
    }
  }
  r.top = t;
  r.bottom = math.max(t, b);
}

/// Splits a run into [k] digits at the columns with the least ink near the
/// expected boundaries.
List<_Run> _splitRun(Int32List cols, _Run r, int k, double digitW) {
  final out = <_Run>[];
  var left = r.left;
  final step = r.width / k;
  for (var i = 1; i < k; i++) {
    final expected = (r.left + step * i).round();
    final radius = math.max(1, (digitW * 0.25).round());
    var bestX = expected;
    var bestInk = 1 << 30;
    for (
      var x = math.max(left + 1, expected - radius);
      x <= math.min(r.right - 1, expected + radius);
      x++
    ) {
      if (cols[x] < bestInk) {
        bestInk = cols[x];
        bestX = x;
      }
    }
    out.add(_Run(left, bestX - 1));
    left = bestX + 1;
  }
  out.add(_Run(left, r.right));
  return out.where((p) => p.width > 0).toList();
}

/// Extracts a centered 64x64 normalized [0.0..1.0] patch matching the
/// training geometry of `assets/models/seven_segment.tflite`.
Float32List _extractDigitPatch64(
  BinaryImage img,
  double left,
  double top,
  double width,
  double height,
) {
  const size = 64;
  const pad = 8;
  const inner = size - 2 * pad; // 48x48 content area
  final patch = Float32List(size * size);
  if (width <= 0 || height <= 0) return patch;

  final scale = math.min(inner / width, inner / height);
  final scaledW = width * scale;
  final scaledH = height * scale;
  final offsetX = (size - scaledW) / 2.0;
  final offsetY = (size - scaledH) / 2.0;

  for (var py = 0; py < size; py++) {
    final sy = ((py - offsetY) / scale + top).round();
    if (sy < 0 || sy >= img.height) continue;
    for (var px = 0; px < size; px++) {
      final sx = ((px - offsetX) / scale + left).round();
      if (sx < 0 || sx >= img.width) continue;
      if (img.atSafe(sx, sy) == 1) {
        patch[py * size + px] = 1.0;
      }
    }
  }
  return patch;
}
