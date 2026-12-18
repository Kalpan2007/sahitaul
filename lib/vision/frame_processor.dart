// lib/vision/frame_processor.dart
// Background isolate for OpenCV preprocessing of YUV420 frames.
// Runs off the main UI thread per CLAUDE.md §4.4.

import 'dart:isolate';
import 'dart:typed_data';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'dart:ui' as ui;

/// Input message for frame processing isolate
class FrameProcessorInput {
  final Uint8List yuvData;
  final int width;
  final int height;
  final ui.Rect cropRect; // Normalized 0-1 coordinates of guide box
  final int rotation; // 0, 90, 180, 270

  const FrameProcessorInput({
    required this.yuvData,
    required this.width,
    required this.height,
    required this.cropRect,
    required this.rotation,
  });
}

/// Output message from frame processing isolate
class FrameProcessorOutput {
  final Uint8List processedBitmap; // Grayscale 64x64 or similar, ready for OCR
  final int width;
  final int height;
  final bool success;
  final String? error;

  const FrameProcessorOutput({
    required this.processedBitmap,
    required this.width,
    required this.height,
    required this.success,
    this.error,
  });
}

/// Isolate entry point for frame processing
Future<void> frameProcessorIsolateEntry(SendPort sendPort) async {
  final receivePort = ReceivePort();
  sendPort.send(receivePort.sendPort);

  await for (final message in receivePort) {
    if (message is FrameProcessorInput) {
      final output = await _processFrame(message);
      sendPort.send(output);
    } else if (message == 'dispose') {
      receivePort.close();
      break;
    }
  }
}

/// Process a single YUV420 frame through OpenCV pipeline
Future<FrameProcessorOutput> _processFrame(FrameProcessorInput input) async {
  try {
    // Convert YUV420 to grayscale Mat
    // YUV420 data: Y plane followed by UV interleaved plane
    // We need to create NV21 format: Y plane + VU interleaved
    final yPlane = input.yuvData;
    final ySize = input.width * input.height;
    final uvSize = ySize ~/ 2;

    // Create NV21 buffer (Y + VU)
    final nv21Buffer = Uint8List(ySize + uvSize);
    nv21Buffer.setRange(0, ySize, yPlane);

    // For YUV420, the UV plane is typically interleaved U,V,U,V...
    // NV21 expects V,U,V,U... so we need to swap
    final uvPlane = yPlane.buffer.asUint8List(ySize, uvSize);
    for (int i = 0; i < uvSize; i += 2) {
      nv21Buffer[ySize + i] = uvPlane[i + 1]; // V
      nv21Buffer[ySize + i + 1] = uvPlane[i]; // U
    }

    // Create Mat from NV21 buffer using Mat.fromList (dartcv4 2.2.2 API)
    // Mat.fromList(rows, cols, type, data)
    final yuvMat = cv.Mat.fromList(
      input.height + input.height ~/ 2,
      input.width,
      cv.MatType.CV_8UC1,
      nv21Buffer,
    );

    // Convert to grayscale using NV21 color conversion (COLOR_YUV2GRAY_NV21 = 106)
    final grayMat = cv.Mat.empty();
    cv.cvtColor(yuvMat, grayMat, 106);

    // Calculate crop rectangle in pixel coordinates
    final cropX = (input.cropRect.left * input.width).round();
    final cropY = (input.cropRect.top * input.height).round();
    final cropW = (input.cropRect.width * input.width).round();
    final cropH = (input.cropRect.height * input.height).round();

    final cropRect = cv.Rect(cropX, cropY, cropW, cropH);

    // Crop to guide box region using getRectSubPix
    // getRectSubPix(image, patchSize, center, dst)
    // patchSize takes (int, int) tuple in dartcv4 2.2.2
    final croppedMat = cv.Mat.empty();
    cv.getRectSubPix(
      grayMat,
      (cropW, cropH),
      cv.Point2f(cropX + cropW / 2.0, cropY + cropH / 2.0),
      croppedMat,
    );

    // Apply rotation if needed
    cv.Mat rotatedMat = croppedMat;
    if (input.rotation != 0) {
      final center = cv.Point2f(croppedMat.cols / 2.0, croppedMat.rows / 2.0);
      final rotMat = cv.getRotationMatrix2D(center, input.rotation.toDouble(), 1.0);
      rotatedMat = cv.Mat.empty();
      cv.warpAffine(
        croppedMat,
        rotatedMat,
        rotMat,
        (croppedMat.cols, croppedMat.rows),
        flags: cv.INTER_LINEAR,
      );
    }

    // Resize to model input size (64x64)
    // resize(src, dst, dsize, fx, fy, interpolation)
    // dsize takes (int, int) tuple in dartcv4 2.2.2
    final resizedMat = cv.Mat.empty();
    cv.resize(
      rotatedMat,
      resizedMat,
      (64, 64),
      0,
      0,
      cv.INTER_AREA,
    );

    // CLAHE (Contrast Limited Adaptive Histogram Equalization)
    final claheMat = cv.Mat.empty();
    final clahe = cv.createCLAHE(clipLimit: 2.0, tileGridSize: (8, 8));
    clahe.apply(resizedMat, claheMat);

    // Adaptive thresholding for clean binary image
    // adaptiveThreshold(src, dst, maxValue, adaptiveMethod, thresholdType, blockSize, C)
    final binaryMat = cv.Mat.empty();
    cv.adaptiveThreshold(
      claheMat,
      binaryMat,
      255,
      1, // ADAPTIVE_THRESH_GAUSSIAN_C
      0, // THRESH_BINARY
      11,
      2,
    );

    // Morphological dilation to connect broken segments
    // getStructuringElement(shape, ksize) takes (int, int) tuple in dartcv4 2.2.2
    // dilate(src, dst, kernel, anchor, iterations, borderType, borderValue)
    final kernel = cv.getStructuringElement(0, (3, 3)); // MORPH_RECT = 0
    final dilatedMat = cv.Mat.empty();
    cv.dilate(binaryMat, dilatedMat, kernel);

    // Optional: Deskew using minAreaRect on largest contour
    final deskewedMat = await _deskewIfNeeded(dilatedMat);

    // Invert if needed (model expects white digits on black background)
    final invertedMat = cv.Mat.empty();
    cv.bitwiseNOT(deskewedMat, invertedMat);

    // Normalize to [0, 1] float for model input
    // convertTo(dst, rtype, alpha, beta) - rtype is MatType enum
    final normalizedMat = cv.Mat.empty();
    invertedMat.convertTo(normalizedMat, cv.MatType.CV_32F, 1.0 / 255.0, 0);

    // Convert to byte list for transfer
    // reshape returns a new Mat, use dataAsFloat32List() to get Float32List
    final reshapedMat = normalizedMat.reshape(1, 64 * 64);
    final floatData = reshapedMat.dataAsFloat32List();
    final outputBytes = Uint8List.fromList(
      floatData.map((e) => (e * 255).round()).toList(),
    );
    reshapedMat.release();

    // Cleanup
    yuvMat.release();
    grayMat.release();
    croppedMat.release();
    if (rotatedMat != croppedMat) rotatedMat.release();
    resizedMat.release();
    claheMat.release();
    binaryMat.release();
    dilatedMat.release();
    kernel.release();
    if (deskewedMat != dilatedMat) deskewedMat.release();
    invertedMat.release();
    normalizedMat.release();

    return FrameProcessorOutput(
      processedBitmap: outputBytes,
      width: 64,
      height: 64,
      success: true,
    );
  } catch (e) {
    return FrameProcessorOutput(
      processedBitmap: Uint8List(0),
      width: 0,
      height: 0,
      success: false,
      error: e.toString(),
    );
  }
}

/// Attempt to deskew the image using minAreaRect on largest contour
Future<cv.Mat> _deskewIfNeeded(cv.Mat binaryMat) async {
  try {
    // Use findContours with output vectors (dartcv4 2.2.2 API)
    // Returns (contours: VecVecPoint, hierarchy: VecVec4i)
    final result = cv.findContours(binaryMat, 0, 2); // RETR_EXTERNAL=0, CHAIN_APPROX_SIMPLE=2
    final contours = result.$1; // VecVecPoint
    final hierarchy = result.$2; // VecVec4i

    if (contours.size() == 0) {
      return binaryMat;
    }

    // Find largest contour by area
    double maxArea = 0;
    int largestIdx = -1;
    for (int i = 0; i < contours.size(); i++) {
      final contour = contours[i]; // VecPoint
      final area = cv.contourArea(contour);
      if (area > maxArea) {
        maxArea = area;
        largestIdx = i;
      }
    }

    if (largestIdx < 0 || maxArea < 100) {
      // Too small, skip deskew
      return binaryMat;
    }

    // Get min area rect - minAreaRect takes a VecPoint (contour)
    final largestContour = contours[largestIdx];
    final rect = cv.minAreaRect(largestContour);
    final angle = rect.angle;

    // Only deskew if angle is significant (> 2 degrees)
    if (angle.abs() > 2.0) {
      final center = cv.Point2f(binaryMat.cols / 2.0, binaryMat.rows / 2.0);
      final rotMat = cv.getRotationMatrix2D(center, angle, 1.0);
      final deskewed = cv.Mat.empty();
      cv.warpAffine(
        binaryMat,
        deskewed,
        rotMat,
        (binaryMat.cols, binaryMat.rows),
        flags: cv.INTER_LINEAR,
      );

      return deskewed;
    }

    return binaryMat;
  } catch (e) {
    return binaryMat;
  }
}

/// High-level controller for the frame processor isolate
class FrameProcessor {
  Isolate? _isolate;
  SendPort? _isolateSendPort;
  ReceivePort? _receivePort;
  bool _initialized = false;

  /// Initialize the background isolate
  Future<void> initialize() async {
    if (_initialized) return;

    _receivePort = ReceivePort();
    _isolate = await Isolate.spawn(frameProcessorIsolateEntry, _receivePort!.sendPort);

    // Wait for the isolate to send back its send port
    _isolateSendPort = await _receivePort!.first as SendPort;
    _initialized = true;
  }

  /// Process a frame asynchronously
  Future<FrameProcessorOutput> processFrame(FrameProcessorInput input) async {
    if (!_initialized || _isolateSendPort == null) {
      throw StateError('FrameProcessor not initialized');
    }

    final responsePort = ReceivePort();
    _isolateSendPort!.send(input);

    final result = await responsePort.first;
    responsePort.close();

    if (result is FrameProcessorOutput) {
      return result;
    } else {
      throw Exception('Unexpected response from frame processor: $result');
    }
  }

  /// Dispose the isolate
  Future<void> dispose() async {
    if (_isolate != null && _isolateSendPort != null) {
      _isolateSendPort!.send('dispose');
      _isolate!.kill(priority: Isolate.immediate);
      _isolate = null;
      _isolateSendPort = null;
      _receivePort?.close();
      _receivePort = null;
      _initialized = false;
    }
  }

  bool get isInitialized => _initialized;
}