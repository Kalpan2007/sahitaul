// AUDIT scanner cause A: the old isolate used ReceivePort.first (closes
// after one message) and never sent a reply port, so the first frame hung
// and the throttle stayed busy forever. Every request must get its answer.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/vision/digit_reader.dart';
import 'package:sahitaul/vision/frame_crop.dart';
import 'package:sahitaul/vision/isolate_reader.dart';

import 'synth_display.dart';

/// Puts an upright image into a sensor frame turned by -[rotation], with
/// row padding, as the camera would deliver it.
YPlane toSensor(GrayImage up, int rotation, {int pad = 16}) {
  final sw = rotation % 180 == 0 ? up.width : up.height;
  final sh = rotation % 180 == 0 ? up.height : up.width;
  final stride = sw + pad;
  final bytes = Uint8List(stride * sh);
  for (var yu = 0; yu < up.height; yu++) {
    for (var xu = 0; xu < up.width; xu++) {
      final int sx, sy;
      switch (rotation) {
        case 90:
          sx = yu;
          sy = sh - 1 - xu;
        case 270:
          sx = sw - 1 - yu;
          sy = xu;
        default:
          sx = xu;
          sy = yu;
      }
      bytes[sy * stride + sx] = up.at(xu, yu);
    }
  }
  return YPlane(bytes: bytes, width: sw, height: sh, rowStride: stride);
}

void main() {
  late IsolateDigitReader reader;
  setUp(() async {
    reader = IsolateDigitReader();
    await reader.load();
  });
  tearDown(() => reader.dispose());

  test('reads a still image in the background isolate', () async {
    final d = renderDisplay('1.100', true, math.Random(11));
    final got = await reader.read(d.image, kgDisplay: true);
    expect(got.text, '1.100');
    expect(got.grams, 1100);
  });

  test('reads a rotated, padded camera frame through the guide box', () async {
    final d = renderDisplay('230', false, math.Random(12));
    final frame = toSensor(d.image, 90);
    final got = await reader.readFrame(
      frame,
      rotation: 90,
      box: const NormRect(0, 0, 1, 1),
      kgDisplay: false,
      withCrop: true,
    );
    expect(got.reading.grams, 230);
    expect(got.crop!.width, d.image.width);
  });

  test('many requests in flight each get their own answer', () async {
    final r = math.Random(13);
    final shows = ['1100', '230', '5', '87'];
    final images = [for (final s in shows) renderDisplay(s, false, r).image];
    final answers = await Future.wait([
      for (final img in images) reader.read(img, kgDisplay: false),
    ]);
    expect([for (final a in answers) a.text], shows);
  });

  test('read after dispose fails instead of hanging', () async {
    await reader.dispose();
    final img = renderDisplay('8', false, math.Random(14)).image;
    expect(reader.read(img, kgDisplay: false), throwsStateError);
  });
}
