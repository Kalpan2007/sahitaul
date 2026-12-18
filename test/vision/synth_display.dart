// Draws synthetic seven-segment scale displays for reader tests
// (TESTING §4.1 "synth_" images). Seeded, so every run is the same.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sahitaul/vision/digit_reader.dart';

class SynthDisplay {
  SynthDisplay(this.image, this.text, this.kg, this.style);
  final GrayImage image;
  final String text;
  final bool kg;
  final String style;

  double get grams => kg ? double.parse(text) * 1000 : double.parse(text);
}

const _segs = {
  '0': 'abcdef',
  '1': 'bc',
  '2': 'abdeg',
  '3': 'abcdg',
  '4': 'bcfg',
  '5': 'acdfg',
  '6': 'acdefg',
  '7': 'abc',
  '8': 'abcdefg',
  '9': 'abcdfg',
};

/// Random reading as the display would show it.
(String, bool) randomReading(math.Random r) {
  if (r.nextBool()) {
    final whole = r.nextInt(10) < 8 ? r.nextInt(10) : 10 + r.nextInt(40);
    final frac = r.nextInt(1000).toString().padLeft(3, '0');
    return ('$whole.$frac', true);
  }
  final digits = 1 + r.nextInt(5);
  var v = r.nextInt(math.pow(10, digits).toInt());
  if (v == 0) v = 5;
  return ('$v', false);
}

/// Draws [text] (digits and at most one '.') as a seven-segment display.
SynthDisplay renderDisplay(
  String text,
  bool kg,
  math.Random r, {
  bool hard = false,
  double? tiltDegrees,
}) {
  final led = r.nextDouble() < 0.4;
  final h = 36.0 + r.nextInt(60);
  final w = h * (0.48 + r.nextDouble() * 0.12);
  final t = h * (0.10 + r.nextDouble() * 0.06);
  final g = h * (0.01 + r.nextDouble() * 0.025);
  final gap = h * (0.22 + r.nextDouble() * 0.2);
  final slant = r.nextDouble() < 0.5 ? 0.0 : r.nextDouble() * 0.2;
  final rot = tiltDegrees != null
      ? tiltDegrees * math.pi / 180
      : (r.nextDouble() * 2 - 1) * (hard ? 6 : 3) * math.pi / 180;
  final digits = text.replaceAll('.', '');
  final pointAfter = text.contains('.') ? text.indexOf('.') - 1 : -1;
  final positions = digits.length + (r.nextDouble() < 0.5 ? r.nextInt(2) : 0);
  final lead = positions - digits.length;

  final bezel = !led && r.nextBool();
  // A bezel sits outside the display window, with clear space inside it.
  final bezelW = h * (0.08 + r.nextDouble() * 0.1);
  final inner = bezel ? bezelW + h * 0.2 : 0.0;
  final marginX = inner + h * (0.3 + r.nextDouble() * 0.5);
  // A forced tilt needs room above and below for the ends of the number.
  final tiltRoom = tiltDegrees == null
      ? 0.0
      : (marginX + (positions * (w + gap)) / 2) * math.sin(rot.abs());
  final marginY = inner + tiltRoom + h * (0.25 + r.nextDouble() * 0.45);
  final width = (marginX * 2 + positions * w + (positions - 1) * gap).ceil();
  final height = (marginY * 2 + h).ceil();

  // Intensities.
  final double bg, fg, ghost;
  if (led) {
    bg = 10.0 + r.nextInt(50);
    fg = bg + 90 + r.nextInt(255 - bg.toInt() - 90 + 1);
    ghost = bg + r.nextInt(10);
  } else {
    bg = 130.0 + r.nextInt(100);
    fg = 10.0 + r.nextInt((bg - 80).toInt());
    ghost = bg - (r.nextDouble() * 0.18 * (bg - fg));
  }
  final bezelColour = 20.0 + r.nextInt(40);

  // Segment rectangles in digit space (origin top left of the digit).
  final rects = <String, List<double>>{
    'a': [g + t / 2, 0, w - g - t / 2, t],
    'd': [g + t / 2, h - t, w - g - t / 2, h],
    'g': [g + t / 2, h / 2 - t / 2, w - g - t / 2, h / 2 + t / 2],
    'f': [0, g + t / 2, t, h / 2 - g],
    'b': [w - t, g + t / 2, w, h / 2 - g],
    'e': [0, h / 2 + g, t, h - g - t / 2],
    'c': [w - t, h / 2 + g, w, h - g - t / 2],
  };
  final ps = t * (1.0 + r.nextDouble() * 0.3);

  // Returns (lit, ghost) for a point in layout space (already unslanted).
  (bool, bool) sample(double lx, double ly) {
    final x = lx - marginX;
    final y = ly - marginY;
    if (y < -1 || y > h + 1) return (false, false);
    final pitch = w + gap;
    final i = (x / pitch).floor();
    if (i < 0 || i >= positions) return (false, false);
    final dx = x - i * pitch;
    final di = i - lead;
    // Decimal point sits in the gap after digit [pointAfter].
    if (di == pointAfter &&
        dx > w + gap / 2 - ps / 2 &&
        dx < w + gap / 2 + ps / 2) {
      if (y > h - ps && y <= h) return (true, false);
    }
    if (dx > w) return (false, false);
    final on = di >= 0 ? _segs[digits[di]]! : '';
    var lit = false;
    var gh = false;
    rects.forEach((name, rc) {
      if (dx >= rc[0] && dx <= rc[2] && y >= rc[1] && y <= rc[3]) {
        if (on.contains(name)) {
          lit = true;
        } else {
          gh = true;
        }
      }
    });
    return (lit, gh);
  }

  final cx = width / 2;
  final cy = height / 2;
  final cosR = math.cos(-rot);
  final sinR = math.sin(-rot);
  final midY = marginY + h / 2;
  final px = Float64List(width * height);
  const ss = 3;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var litN = 0;
      var ghostN = 0;
      for (var sy = 0; sy < ss; sy++) {
        for (var sx = 0; sx < ss; sx++) {
          final fx = x + (sx + 0.5) / ss - cx;
          final fy = y + (sy + 0.5) / ss - cy;
          final rx = fx * cosR - fy * sinR + cx;
          final ry = fx * sinR + fy * cosR + cy;
          final ux = rx - slant * (midY - ry);
          final (l, gh) = sample(ux, ry);
          if (l) {
            litN++;
          } else if (gh) {
            ghostN++;
          }
        }
      }
      const n = ss * ss;
      var v = bg + (fg - bg) * litN / n + (ghost - bg) * ghostN / n;
      if (bezel && tiltDegrees == null) {
        if (x < bezelW ||
            y < bezelW ||
            x >= width - bezelW ||
            y >= height - bezelW) {
          v = bezelColour;
        }
      } else if (bezel) {
        // A tilted display tilts with its bezel; the case around it is
        // bezel-coloured too.
        final fx = x + 0.5 - cx;
        final fy = y + 0.5 - cy;
        final rx = fx * cosR - fy * sinR + cx;
        final ry = fx * sinR + fy * cosR + cy;
        final top = tiltRoom;
        final bottom = height - tiltRoom;
        if (rx < bezelW ||
            rx >= width - bezelW ||
            ry < top + bezelW ||
            ry >= bottom - bezelW) {
          v = bezelColour;
        }
      }
      px[y * width + x] = v;
    }
  }

  // Glare: a soft bright patch.
  if (r.nextDouble() < (hard ? 0.5 : 0.3)) {
    final gx = r.nextDouble() * width;
    final gy = r.nextDouble() * height;
    final sigma = h * (0.5 + r.nextDouble());
    final amp = 30 + r.nextDouble() * (hard ? 90 : 60);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final d2 = (x - gx) * (x - gx) + (y - gy) * (y - gy);
        px[y * width + x] += amp * math.exp(-d2 / (2 * sigma * sigma));
      }
    }
  }

  // Dim light: squeeze the range.
  if (r.nextDouble() < 0.25) {
    final k = hard ? 0.35 + r.nextDouble() * 0.3 : 0.5 + r.nextDouble() * 0.3;
    for (var i = 0; i < px.length; i++) {
      px[i] = 40 + (px[i] - 40) * k;
    }
  }

  // Blur.
  final blur = r.nextInt(hard ? 3 : 2);
  if (blur > 0) _boxBlur(px, width, height, blur);

  // Noise.
  final sigma = r.nextDouble() * (hard ? 14 : 8);
  final out = Uint8List(width * height);
  for (var i = 0; i < px.length; i++) {
    final u1 = r.nextDouble().clamp(1e-9, 1.0);
    final u2 = r.nextDouble();
    final n = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
    out[i] = (px[i] + n * sigma).round().clamp(0, 255);
  }
  final style =
      '${led ? 'LED' : 'LCD'} h=${h.toInt()} slant=${slant.toStringAsFixed(2)} '
      'rot=${(rot * 180 / math.pi).toStringAsFixed(1)} blur=$blur '
      'noise=${sigma.toStringAsFixed(0)}${bezel ? ' bezel' : ''}';
  return SynthDisplay(GrayImage(width, height, out), text, kg, style);
}

void _boxBlur(Float64List px, int w, int h, int r) {
  final tmp = Float64List(px.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var s = 0.0;
      var n = 0;
      for (var k = -r; k <= r; k++) {
        final xx = x + k;
        if (xx < 0 || xx >= w) continue;
        s += px[y * w + xx];
        n++;
      }
      tmp[y * w + x] = s / n;
    }
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var s = 0.0;
      var n = 0;
      for (var k = -r; k <= r; k++) {
        final yy = y + k;
        if (yy < 0 || yy >= h) continue;
        s += tmp[yy * w + x];
        n++;
      }
      px[y * w + x] = s / n;
    }
  }
}
