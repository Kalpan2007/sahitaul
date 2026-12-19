// Small grayscale / binary image operations for the display reader.
// Pure Dart (no Flutter, no OpenCV) so it runs in tests and isolates.

import 'dart:math' as math;
import 'dart:typed_data';

import '../digit_reader.dart';

/// Shrinks [img] so its height is at most [maxHeight] (area average).
GrayImage shrinkToHeight(GrayImage img, int maxHeight) {
  if (img.height <= maxHeight) return img;
  final scale = img.height / maxHeight;
  final w = math.max(1, (img.width / scale).round());
  final h = maxHeight;
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    final y0 = (y * scale).floor();
    final y1 = math.min(img.height, ((y + 1) * scale).ceil());
    for (var x = 0; x < w; x++) {
      final x0 = (x * scale).floor();
      final x1 = math.min(img.width, ((x + 1) * scale).ceil());
      var sum = 0;
      var n = 0;
      for (var yy = y0; yy < y1; yy++) {
        final row = yy * img.width;
        for (var xx = x0; xx < x1; xx++) {
          sum += img.pixels[row + xx];
          n++;
        }
      }
      out[y * w + x] = n == 0 ? 0 : sum ~/ n;
    }
  }
  return GrayImage(w, h, out);
}

/// Angle in whole degrees (within ±[maxDegrees]) that [rotate] needs to
/// make the digit row level. Seven-segment digits have strong horizontal
/// edges (top, middle and bottom segments) that line up along the row:
/// turned by the right angle, those edges fall into the fewest, sharpest
/// rows. Each angle is scored by the sum of squares of that row profile.
int estimateTilt(GrayImage img, {int maxDegrees = 16}) {
  final w = img.width;
  final h = img.height;
  if (w < 3 || h < 3) return 0;
  // Vertical brightness change marks horizontal edges, for LED and LCD.
  final grad = Int32List(w * h);
  var maxGrad = 0;
  for (var y = 1; y < h - 1; y++) {
    for (var x = 0; x < w; x++) {
      final g = (img.at(x, y + 1) - img.at(x, y - 1)).abs();
      grad[y * w + x] = g;
      if (g > maxGrad) maxGrad = g;
    }
  }
  if (maxGrad == 0) return 0;
  final xs = <double>[];
  final ys = <double>[];
  final ws = <double>[];
  final cut = maxGrad * 0.3;
  for (var i = 0; i < grad.length; i++) {
    if (grad[i] < cut) continue;
    xs.add(i % w - (w - 1) / 2);
    ys.add(i ~/ w - (h - 1) / 2);
    ws.add(grad[i].toDouble());
  }
  final reach = (math.sqrt(w * w + h * h) / 2).ceil() + 1;
  final bins = Float64List(reach * 2 + 1);
  var best = 0;
  var bestScore = -1.0;
  // Smallest angle first, so a tie keeps the image as it is.
  for (var step = 0; step <= maxDegrees * 2; step++) {
    final deg = step.isOdd ? (step + 1) ~/ 2 : -(step ~/ 2);
    final a = deg * math.pi / 180;
    final s = math.sin(a);
    final c = math.cos(a);
    bins.fillRange(0, bins.length, 0);
    for (var i = 0; i < xs.length; i++) {
      bins[(s * xs[i] + c * ys[i]).round() + reach] += ws[i];
    }
    var score = 0.0;
    for (final v in bins) {
      score += v * v;
    }
    if (score > bestScore * (1 + 1e-9)) {
      bestScore = score;
      best = deg;
    }
  }
  return best;
}

/// Rotates [img] by [degrees] about its centre (bilinear, same size).
/// Pixels from outside the image repeat its edge, so no hard border is
/// drawn that could look like a display frame.
GrayImage rotate(GrayImage img, double degrees) {
  final w = img.width;
  final h = img.height;
  final a = degrees * math.pi / 180;
  final cosA = math.cos(a);
  final sinA = math.sin(a);
  final cx = (w - 1) / 2;
  final cy = (h - 1) / 2;
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      // Where this output pixel comes from in the source.
      final dx = x - cx;
      final dy = y - cy;
      final sx = (dx * cosA + dy * sinA + cx).clamp(0.0, w - 1.0);
      final sy = (-dx * sinA + dy * cosA + cy).clamp(0.0, h - 1.0);
      final x0 = sx.floor();
      final y0 = sy.floor();
      final x1 = math.min(x0 + 1, w - 1);
      final y1 = math.min(y0 + 1, h - 1);
      final fx = sx - x0;
      final fy = sy - y0;
      final top = img.at(x0, y0) * (1 - fx) + img.at(x1, y0) * fx;
      final bottom = img.at(x0, y1) * (1 - fx) + img.at(x1, y1) * fx;
      out[y * w + x] = (top * (1 - fy) + bottom * fy).round();
    }
  }
  return GrayImage(w, h, out);
}

/// Stretches contrast so the [lowPct] and [highPct] percentiles map to
/// 0 and 255. Returns the stretched image and the original spread.
(GrayImage, int) stretchContrast(
  GrayImage img, {
  double lowPct = 0.02,
  double highPct = 0.98,
}) {
  final hist = List<int>.filled(256, 0);
  for (final p in img.pixels) {
    hist[p]++;
  }
  final n = img.pixels.length;
  int percentile(double q) {
    final target = (n * q).floor();
    var acc = 0;
    for (var i = 0; i < 256; i++) {
      acc += hist[i];
      if (acc > target) return i;
    }
    return 255;
  }

  final lo = percentile(lowPct);
  final hi = percentile(highPct);
  final spread = hi - lo;
  if (spread <= 0) return (img, 0);
  final lut = Uint8List(256);
  for (var i = 0; i < 256; i++) {
    lut[i] = ((i - lo) * 255 / spread).round().clamp(0, 255);
  }
  final out = Uint8List(n);
  for (var i = 0; i < n; i++) {
    out[i] = lut[img.pixels[i]];
  }
  return (GrayImage(img.width, img.height, out), spread);
}

/// Binary image: 1 = ink, 0 = background.
class BinaryImage {
  BinaryImage(this.width, this.height, this.bits);
  BinaryImage.empty(this.width, this.height) : bits = Uint8List(width * height);

  final int width;
  final int height;
  final Uint8List bits;

  int at(int x, int y) => bits[y * width + x];

  /// Ink outside the image counts as background.
  int atSafe(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) return 0;
    return bits[y * width + x];
  }

  BinaryImage copy() => BinaryImage(width, height, Uint8List.fromList(bits));

  /// For the debug overlay: ink drawn black on white.
  GrayImage toGray() {
    final out = Uint8List(bits.length);
    for (var i = 0; i < bits.length; i++) {
      out[i] = bits[i] == 1 ? 0 : 255;
    }
    return GrayImage(width, height, out);
  }
}

/// 3x3 morphological closing (dilate then erode) to bridge 1px gaps between
/// 7-segment bars without thickening digits or merging separate digits.
BinaryImage morphClose(BinaryImage src) {
  final w = src.width;
  final h = src.height;
  final dil = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var on = 0;
      for (var dy = -1; dy <= 1 && on == 0; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx;
          if (xx >= 0 && xx < w && src.bits[yy * w + xx] == 1) {
            on = 1;
            break;
          }
        }
      }
      dil[y * w + x] = on;
    }
  }
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var all = 1;
      for (var dy = -1; dy <= 1 && all == 1; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) {
          all = 0;
          break;
        }
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx;
          if (xx < 0 || xx >= w || dil[yy * w + xx] == 0) {
            all = 0;
            break;
          }
        }
      }
      out[y * w + x] = all;
    }
  }
  return BinaryImage(w, h, out);
}

/// Adaptive threshold. A pixel is ink when it differs from the local mean,
/// in the [polarity] direction (+1 brighter = LED, -1 darker = LCD), by
/// more than [fraction] of the local contrast (mean to the local extreme)
/// and by at least [minDiff] grey levels. Areas whose contrast is below
/// [minContrast] have no ink. Being relative to the local contrast keeps
/// the faint "ghost" segments of LCDs as background, and copes with glare.
BinaryImage adaptiveThreshold(
  GrayImage img, {
  required int polarity,
  required int window,
  int minDiff = 20,
  int minContrast = 60,
  double fraction = 0.45,
}) {
  final w = img.width;
  final h = img.height;
  // Integral image with one extra row and column.
  final stride = w + 1;
  final integral = Int64List(stride * (h + 1));
  for (var y = 0; y < h; y++) {
    var rowSum = 0;
    for (var x = 0; x < w; x++) {
      rowSum += img.pixels[y * w + x];
      integral[(y + 1) * stride + x + 1] =
          integral[y * stride + x + 1] + rowSum;
    }
  }

  // Local extreme (max for LED, min for LCD) from a grid of blocks, taken
  // over the 3 x 3 blocks around each pixel.
  final bs = math.max(4, window ~/ 2);
  final bw = (w + bs - 1) ~/ bs;
  final bh = (h + bs - 1) ~/ bs;
  final start = polarity > 0 ? 0 : 255;
  final block = Int32List(bw * bh)..fillRange(0, bw * bh, start);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y ~/ bs) * bw + x ~/ bs;
      final p = img.pixels[y * w + x];
      if (polarity > 0 ? p > block[i] : p < block[i]) block[i] = p;
    }
  }
  final extreme = Int32List(bw * bh);
  for (var by = 0; by < bh; by++) {
    for (var bx = 0; bx < bw; bx++) {
      var e = start;
      for (var dy = -1; dy <= 1; dy++) {
        final yy = by + dy;
        if (yy < 0 || yy >= bh) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = bx + dx;
          if (xx < 0 || xx >= bw) continue;
          final v = block[yy * bw + xx];
          if (polarity > 0 ? v > e : v < e) e = v;
        }
      }
      extreme[by * bw + bx] = e;
    }
  }

  final r = math.max(1, window ~/ 2);
  final out = BinaryImage.empty(w, h);
  for (var y = 0; y < h; y++) {
    final y0 = math.max(0, y - r);
    final y1 = math.min(h, y + r + 1);
    for (var x = 0; x < w; x++) {
      final x0 = math.max(0, x - r);
      final x1 = math.min(w, x + r + 1);
      final sum =
          integral[y1 * stride + x1] -
          integral[y0 * stride + x1] -
          integral[y1 * stride + x0] +
          integral[y0 * stride + x0];
      final mean = sum / ((y1 - y0) * (x1 - x0));
      final contrast = polarity * (extreme[(y ~/ bs) * bw + x ~/ bs] - mean);
      if (contrast < minContrast) continue;
      final diff = polarity * (img.pixels[y * w + x] - mean);
      if (diff > minDiff && diff > fraction * contrast) {
        out.bits[y * w + x] = 1;
      }
    }
  }
  return out;
}

class Blob {
  Blob(this.minX, this.minY, this.maxX, this.maxY, this.area, this.members);
  int minX, minY, maxX, maxY, area;
  final List<int> members;
  bool touchesBorder = false;
  int get width => maxX - minX + 1;
  int get height => maxY - minY + 1;
  double get centreX => (minX + maxX) / 2;
  double get centreY => (minY + maxY) / 2;
}

/// Connected ink regions (8-connected).
List<Blob> findBlobs(BinaryImage b) {
  final w = b.width;
  final h = b.height;
  final seen = Uint8List(w * h);
  final stack = <int>[];
  final blobs = <Blob>[];
  for (var start = 0; start < w * h; start++) {
    if (b.bits[start] == 0 || seen[start] != 0) continue;
    final blob = Blob(w, h, -1, -1, 0, <int>[]);
    stack.add(start);
    seen[start] = 1;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      blob.members.add(i);
      final x = i % w;
      final y = i ~/ w;
      blob.area++;
      if (x < blob.minX) blob.minX = x;
      if (x > blob.maxX) blob.maxX = x;
      if (y < blob.minY) blob.minY = y;
      if (y > blob.maxY) blob.maxY = y;
      if (x == 0 || y == 0 || x == w - 1 || y == h - 1) {
        blob.touchesBorder = true;
      }
      for (var dy = -1; dy <= 1; dy++) {
        final ny = y + dy;
        if (ny < 0 || ny >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          if (nx < 0 || nx >= w) continue;
          final j = ny * w + nx;
          if (b.bits[j] == 1 && seen[j] == 0) {
            seen[j] = 1;
            stack.add(j);
          }
        }
      }
    }
    blobs.add(blob);
  }
  return blobs;
}

/// Frame-like regions: touching the border and wider than [maxWidth] or
/// taller than [maxHeight] (the display bezel or the case around it).
List<Blob> frameBlobs(
  BinaryImage b, {
  required int maxWidth,
  required int maxHeight,
}) => [
  for (final blob in findBlobs(b))
    if (blob.touchesBorder &&
        (blob.width > maxWidth || blob.height > maxHeight))
      blob,
];

/// Paints [blobs] (grown by [grow] pixels) with the median grey of the
/// rest of the image, so a dark bezel no longer dominates the contrast.
GrayImage paintOut(GrayImage img, List<Blob> blobs, int grow) {
  final w = img.width;
  final h = img.height;
  final mask = Uint8List(w * h);
  for (final blob in blobs) {
    for (final i in blob.members) {
      final x = i % w;
      final y = i ~/ w;
      for (var dy = -grow; dy <= grow; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -grow; dx <= grow; dx++) {
          final xx = x + dx;
          if (xx < 0 || xx >= w) continue;
          mask[yy * w + xx] = 1;
        }
      }
    }
  }
  final hist = List<int>.filled(256, 0);
  var n = 0;
  for (var i = 0; i < w * h; i++) {
    if (mask[i] == 0) {
      hist[img.pixels[i]]++;
      n++;
    }
  }
  if (n == 0) return img;
  var median = 0;
  for (var acc = 0; median < 256; median++) {
    acc += hist[median];
    if (acc * 2 >= n) break;
  }
  final out = Uint8List.fromList(img.pixels);
  for (var i = 0; i < w * h; i++) {
    if (mask[i] == 1) out[i] = median;
  }
  return GrayImage(w, h, out);
}

void erase(BinaryImage b, Blob blob) {
  for (final i in blob.members) {
    b.bits[i] = 0;
  }
}

/// Removes noise (smaller than [minArea]) and frame-like regions (touching
/// the border and wider than [maxFrameWidth] or taller than
/// [maxFrameHeight]). Edits in place. Returns how many removed frame pixels
/// lay well inside the image: a high count means digits were joined to the
/// display frame and removed with it.
int removeNoiseAndFrame(
  BinaryImage b, {
  required int minArea,
  required int maxFrameWidth,
  required int maxFrameHeight,
}) {
  final w = b.width;
  final h = b.height;
  final inset = (math.min(w, h) * 0.15).round();
  var inside = 0;
  for (final blob in findBlobs(b)) {
    final isNoise = blob.area < minArea;
    final isFrame =
        blob.touchesBorder &&
        (blob.width > maxFrameWidth || blob.height > maxFrameHeight);
    if (!isNoise && !isFrame) continue;
    if (isFrame) {
      for (final i in blob.members) {
        final x = i % w;
        final y = i ~/ w;
        if (x > inset && x < w - inset && y > inset && y < h - inset) inside++;
      }
    }
    erase(b, blob);
  }
  return inside;
}
