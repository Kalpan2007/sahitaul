// Camera frame geometry, pure Dart (testable, isolate-safe).
//
// - The Y (luminance) plane of a YUV420 frame is already grayscale; rows
//   may be padded (rowStride > width) and the last row may be unpadded.
// - Frames come in sensor orientation; [rotation] (0/90/180/270, clockwise)
//   turns them upright, as the user sees the preview.
// - The guide box is drawn on screen over a cover-fitted preview, so it is
//   mapped through the cover fit before cropping.

import 'dart:math' as math;
import 'dart:typed_data';

import 'digit_reader.dart';

class YPlane {
  const YPlane({
    required this.bytes,
    required this.width,
    required this.height,
    required this.rowStride,
    this.uBytes,
    this.vBytes,
    this.uvRowStride = 0,
    this.uvPixelStride = 1,
  });
  final Uint8List bytes;
  final int width;
  final int height;
  final int rowStride;
  final Uint8List? uBytes;
  final Uint8List? vBytes;
  final int uvRowStride;
  final int uvPixelStride;
}

/// A rectangle in 0–1 coordinates.
class NormRect {
  const NormRect(this.left, this.top, this.width, this.height);
  final double left, top, width, height;

  @override
  String toString() => 'NormRect($left, $top, $width, $height)';
}

class Size2 {
  const Size2(this.width, this.height);
  final double width, height;
}

/// Upright size of a sensor frame after [rotation].
Size2 uprightSize(int width, int height, int rotation) => rotation % 180 == 0
    ? Size2(width.toDouble(), height.toDouble())
    : Size2(height.toDouble(), width.toDouble());

/// Maps a box on screen (0–1 of the preview widget) to 0–1 of the upright
/// image, when the image is scaled to cover the widget and centred.
NormRect screenBoxToImage({
  required Size2 screen,
  required Size2 image,
  required NormRect boxOnScreen,
}) {
  final scale = math.max(
    screen.width / image.width,
    screen.height / image.height,
  );
  final ox = (screen.width - image.width * scale) / 2;
  final oy = (screen.height - image.height * scale) / 2;
  double ix(double sx) => (sx * screen.width - ox) / scale / image.width;
  double iy(double sy) => (sy * screen.height - oy) / scale / image.height;
  final l = ix(boxOnScreen.left);
  final t = iy(boxOnScreen.top);
  final r = ix(boxOnScreen.left + boxOnScreen.width);
  final b = iy(boxOnScreen.top + boxOnScreen.height);
  return NormRect(l, t, r - l, b - t);
}

/// Crops [box] (0–1 of the upright image) out of [plane], turning it
/// upright. Averages blocks so the result is at most [maxHeight] tall.
GrayImage cropUpright(
  YPlane plane, {
  required int rotation,
  required NormRect box,
  int maxHeight = 240,
}) {
  final rot = ((rotation % 360) + 360) % 360;
  final up = uprightSize(plane.width, plane.height, rot);
  final uw = up.width.toInt();
  final uh = up.height.toInt();
  int clampX(double v) => v.round().clamp(0, uw);
  int clampY(double v) => v.round().clamp(0, uh);
  final x0 = clampX(box.left * uw);
  final y0 = clampY(box.top * uh);
  final x1 = math.max(x0 + 1, clampX((box.left + box.width) * uw));
  final y1 = math.max(y0 + 1, clampY((box.top + box.height) * uh));
  final cw = math.min(x1, uw) - x0;
  final ch = math.min(y1, uh) - y0;

  final step = math.max(1, (ch / maxHeight).ceil());
  final ow = math.max(1, cw ~/ step);
  final oh = math.max(1, ch ~/ step);
  final out = Uint8List(ow * oh);
  final w = plane.width;
  final h = plane.height;
  final stride = plane.rowStride;
  final bytes = plane.bytes;
  final uBytes = plane.uBytes;
  final vBytes = plane.vBytes;
  final uvStride = plane.uvRowStride;
  final uvPixStride = math.max(1, plane.uvPixelStride);
  final hasChroma = uBytes != null && vBytes != null && uvStride > 0;

  int samplePixel(int xu, int yu) {
    final int sx, sy;
    switch (rot) {
      case 90:
        sx = yu;
        sy = h - 1 - xu;
      case 180:
        sx = w - 1 - xu;
        sy = h - 1 - yu;
      case 270:
        sx = w - 1 - yu;
        sy = xu;
      default:
        sx = xu;
        sy = yu;
    }
    final yi = sy * stride + sx;
    if (yi < 0 || yi >= bytes.length) return -1;
    final yVal = bytes[yi];
    if (!hasChroma) return yVal;

    final uvIdx = (sy >> 1) * uvStride + (sx >> 1) * uvPixStride;
    if (uvIdx < 0 || uvIdx >= uBytes.length || uvIdx >= vBytes.length) {
      return yVal;
    }
    final uVal = uBytes[uvIdx];
    final vVal = vBytes[uvIdx];
    // Boost glowing Red LEDs (high V) and Green LEDs (low V, low U)
    // while leaving neutral gray/white reflections & LCDs untouched.
    final redBoost = vVal > 136 ? ((vVal - 136) * 2.4).round() : 0;
    final greenBoost = (vVal < 122 && uVal < 125)
        ? (((122 - vVal) * 1.6) + ((125 - uVal) * 1.1)).round()
        : 0;
    final chromaBoost = math.max(redBoost, greenBoost);
    // Only boost bright pixels (glowing LEDs); keep dark LCD digits untouched.
    if (yVal < 90 || chromaBoost < 14) return yVal;
    return math.min(255, (yVal * 0.65).round() + chromaBoost);
  }

  for (var oy = 0; oy < oh; oy++) {
    for (var ox = 0; ox < ow; ox++) {
      var sum = 0;
      var n = 0;
      for (var dy = 0; dy < step; dy++) {
        final yu = y0 + oy * step + dy;
        if (yu >= uh) break;
        for (var dx = 0; dx < step; dx++) {
          final xu = x0 + ox * step + dx;
          if (xu >= uw) break;
          final px = samplePixel(xu, yu);
          if (px >= 0) {
            sum += px;
            n++;
          }
        }
      }
      out[oy * ow + ox] = n == 0 ? 0 : sum ~/ n;
    }
  }
  return GrayImage(ow, oh, out);
}
