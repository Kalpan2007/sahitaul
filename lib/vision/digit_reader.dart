// Interface between the camera UI and the digit reader.
// No Flutter imports, so readers can be tested on still images.

import 'dart:typed_data';

/// An 8-bit grayscale image, row by row, no padding.
class GrayImage {
  GrayImage(this.width, this.height, this.pixels)
    : assert(pixels.length == width * height);

  final int width;
  final int height;
  final Uint8List pixels;

  int at(int x, int y) => pixels[y * width + x];
}

/// What the reader saw in one frame.
class FrameReading {
  const FrameReading({
    required this.text,
    required this.grams,
    required this.minConfidence,
    this.processed,
    this.digitBoxes = const [],
    this.note,
    this.elapsed = Duration.zero,
  });

  const FrameReading.unreadable(
    String why, {
    this.processed,
    this.elapsed = Duration.zero,
  }) : text = null,
       grams = null,
       minConfidence = 0,
       digitBoxes = const [],
       note = why;

  /// Characters read, e.g. `1.100`. Null when nothing was readable.
  final String? text;

  /// The reading converted to grams, using the scale's display unit.
  final double? grams;

  /// Lowest digit score in this frame (PRD §6.2.5: < 0.8 means unsure).
  final double minConfidence;

  /// The cleaned-up binary image the digits were read from (debug overlay).
  final GrayImage? processed;

  /// Digit boxes in [processed] coordinates: (x, y, w, h).
  final List<(int, int, int, int)> digitBoxes;

  /// Why the frame was unreadable, for the debug overlay.
  final String? note;

  final Duration elapsed;

  bool get isReadable => grams != null;
}

/// Thrown by [DigitReader.load] when the model is missing or fails to load.
class DigitReaderUnavailable implements Exception {
  const DigitReaderUnavailable(this.reason);
  final String reason;

  static const userMessage = 'Camera reading is not available on this phone.';

  @override
  String toString() => 'DigitReaderUnavailable: $reason';
}

abstract class DigitReader {
  /// Loads the model. Throws [DigitReaderUnavailable] on failure.
  Future<void> load();

  /// Reads one grayscale crop of the scale display.
  /// [kgDisplay]: the scale shows kg with 3 decimals (`1.100`), else grams.
  Future<FrameReading> read(GrayImage crop, {required bool kgDisplay});

  Future<void> dispose();
}

typedef DigitReaderFactory = DigitReader Function();
