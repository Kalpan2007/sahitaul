// AUDIT scanner causes B (stride / plane bounds), C (rotation) and
// D (guide box in the wrong coordinate space).
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/vision/frame_crop.dart';

/// A 6 x 4 sensor image with row padding; pixel value = 10*y + x.
YPlane plane({int stride = 8}) {
  const w = 6, h = 4;
  final bytes = Uint8List(stride * (h - 1) + w); // last row unpadded
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      bytes[y * stride + x] = 10 * y + x;
    }
  }
  return YPlane(bytes: bytes, width: w, height: h, rowStride: stride);
}

void main() {
  const full = NormRect(0, 0, 1, 1);

  test('rotation 0 keeps rows and skips the stride padding', () {
    final g = cropUpright(plane(), rotation: 0, box: full);
    expect((g.width, g.height), (6, 4));
    expect(g.at(0, 0), 0);
    expect(g.at(5, 0), 5);
    expect(g.at(0, 3), 30);
    expect(g.at(5, 3), 35);
  });

  test('rotation 90: sensor left column becomes the top row', () {
    final g = cropUpright(plane(), rotation: 90, box: full);
    expect((g.width, g.height), (4, 6));
    // Rotating clockwise: top-left of the upright image is the sensor's
    // bottom-left pixel.
    expect(g.at(0, 0), 30);
    expect(g.at(3, 0), 0);
    expect(g.at(0, 5), 35);
    expect(g.at(3, 5), 5);
  });

  test('rotation 180 and 270', () {
    final g180 = cropUpright(plane(), rotation: 180, box: full);
    expect(g180.at(0, 0), 35);
    expect(g180.at(5, 3), 0);
    final g270 = cropUpright(plane(), rotation: 270, box: full);
    expect((g270.width, g270.height), (4, 6));
    expect(g270.at(0, 0), 5);
    expect(g270.at(3, 5), 30);
  });

  test('crop box is taken in upright coordinates', () {
    // Upright (rotation 90) image is 4 wide, 6 tall. Take its right half,
    // top third: upright x 2..3, y 0..1.
    final g = cropUpright(
      plane(),
      rotation: 90,
      box: const NormRect(0.5, 0, 0.5, 1 / 3),
    );
    expect((g.width, g.height), (2, 2));
    expect(g.at(0, 0), 10);
    expect(g.at(1, 0), 0);
    expect(g.at(0, 1), 11);
  });

  test('a short final row (no padding) is never read past its end', () {
    expect(
      () => cropUpright(plane(stride: 7), rotation: 90, box: full),
      returnsNormally,
    );
  });

  test('large crops are averaged down to maxHeight', () {
    const w = 400, h = 300;
    final bytes = Uint8List(w * h)..fillRange(0, w * h, 200);
    final g = cropUpright(
      YPlane(bytes: bytes, width: w, height: h, rowStride: w),
      rotation: 0,
      box: full,
      maxHeight: 100,
    );
    expect(g.height, 100);
    expect(g.width, 133);
    expect(g.at(50, 50), 200);
  });

  group('screen guide box → image box (cover fit)', () {
    test('same aspect: identity', () {
      final r = screenBoxToImage(
        screen: const Size2(100, 200),
        image: const Size2(300, 600),
        boxOnScreen: const NormRect(0.1, 0.2, 0.8, 0.3),
      );
      expect(r.left, closeTo(0.1, 1e-9));
      expect(r.top, closeTo(0.2, 1e-9));
      expect(r.width, closeTo(0.8, 1e-9));
      expect(r.height, closeTo(0.3, 1e-9));
    });

    test('image taller than screen: top and bottom are cut off', () {
      // Screen 100x100, image 100x200 scaled to cover: 100x200, 50 cut
      // above and below. The whole screen is the image's middle half.
      final r = screenBoxToImage(
        screen: const Size2(100, 100),
        image: const Size2(100, 200),
        boxOnScreen: const NormRect(0, 0, 1, 1),
      );
      expect(r.left, closeTo(0, 1e-9));
      expect(r.top, closeTo(0.25, 1e-9));
      expect(r.width, closeTo(1, 1e-9));
      expect(r.height, closeTo(0.5, 1e-9));
    });

    test('image wider than screen: sides are cut off', () {
      final r = screenBoxToImage(
        screen: const Size2(100, 200),
        image: const Size2(400, 400),
        boxOnScreen: const NormRect(0.25, 0.25, 0.5, 0.5),
      );
      // Image scaled to 200x200, 50 cut each side; box x 25..75 on screen
      // is image x 75..125 of 200.
      expect(r.left, closeTo(0.375, 1e-9));
      expect(r.width, closeTo(0.25, 1e-9));
      expect(r.top, closeTo(0.25, 1e-9));
      expect(r.height, closeTo(0.5, 1e-9));
    });
  });
}
