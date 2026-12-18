// lib/vision/seven_segment_scanner.dart
// High-level controller combining camera, frame processing, OCR, and voting.
// Exposes Stream<double?> stabilizedWeight for UI consumption.

import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:camera/camera.dart';
import 'camera_scanner_view.dart';
import 'frame_processor.dart';
import 'ocr_inference.dart';
import 'frame_voter.dart';
import 'dart:ui' as ui;

/// High-level 7-segment scanner controller
class SevenSegmentScanner {
  final FrameProcessor _frameProcessor = FrameProcessor();
  final OCRInference _ocrInference = OCRInference();
  final FrameVoter _frameVoter = FrameVoter();

  CameraController? _cameraController;
  bool _isRunning = false;
  bool _disposed = false;

  // Stream controller for stabilized weight
  final StreamController<double?> _weightController =
      StreamController<double?>.broadcast();

  // Stream controller for live candidate (not yet locked)
  final StreamController<double?> _liveController =
      StreamController<double?>.broadcast();

  // Stream controller for lock status
  final StreamController<bool> _lockController =
      StreamController<bool>.broadcast();

  /// Stream of stabilized weight (null when not confident)
  Stream<double?> get stabilizedWeight => _weightController.stream;

  /// Stream of live candidate weight
  Stream<double?> get liveCandidate => _liveController.stream;

  /// Stream of lock status
  Stream<bool> get isLocked => _lockController.stream;

  /// Initialize all components
  Future<void> initialize() async {
    if (_disposed) throw StateError('Scanner already disposed');

    // Initialize frame processor isolate
    await _frameProcessor.initialize();

    // Initialize OCR inference isolate
    await _ocrInference.initialize();

    // Camera will be initialized by CameraScannerView widget
  }

  /// Set camera controller (from CameraScannerView)
  void setCameraController(CameraController controller) {
    _cameraController = controller;
  }

  /// Process a frame from the camera
  Future<void> processFrame(CameraImage image, ui.Rect cropRect, int rotation) async {
    if (!_isRunning || _disposed) return;

    try {
      // Step 1: Preprocess frame in background isolate
      final frameInput = FrameProcessorInput(
        yuvData: image.planes[0].bytes, // Y plane
        width: image.width,
        height: image.height,
        cropRect: cropRect,
        rotation: rotation,
      );

      final frameOutput = await _frameProcessor.processFrame(frameInput);

      if (!frameOutput.success) {
        debugPrint('Frame processing failed: ${frameOutput.error}');
        return;
      }

      // Step 2: Run OCR inference on processed bitmap
      final ocrInput = OCRInferenceInput(
        processedBitmap: frameOutput.processedBitmap,
        width: frameOutput.width,
        height: frameOutput.height,
      );

      final ocrOutput = await _ocrInference.runInference(ocrInput);

      if (!ocrOutput.success) {
        debugPrint('OCR inference failed: ${ocrOutput.error}');
        return;
      }

      // Step 3: Vote on the reading
      final voteResult = _frameVoter.vote(ocrOutput.weightGrams);

      // Step 4: Emit results
      _liveController.add(voteResult.liveCandidate);
      _lockController.add(voteResult.isLocked);

      if (voteResult.isLocked && voteResult.stabilizedWeight != null) {
        _weightController.add(voteResult.stabilizedWeight);
      } else {
        _weightController.add(null);
      }

    } catch (e) {
      debugPrint('Frame processing pipeline error: $e');
    }
  }

  /// Start the scanner
  void start() {
    _isRunning = true;
    _frameVoter.reset();
  }

  /// Stop the scanner
  void stop() {
    _isRunning = false;
  }

  /// Override with manual keypad entry
  void setManualWeight(double weight) {
    _frameVoter.setLockedWeight(weight);
    _weightController.add(weight);
    _liveController.add(weight);
    _lockController.add(true);
  }

  /// Reset voter (e.g., when user wants to re-scan)
  void reset() {
    _frameVoter.reset();
    _weightController.add(null);
    _liveController.add(null);
    _lockController.add(false);
  }

  /// Dispose all resources
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;

    _isRunning = false;

    // Stop camera stream
    await _cameraController?.stopImageStream();
    await _cameraController?.dispose();
    _cameraController = null;

    // Dispose isolates
    await _frameProcessor.dispose();
    await _ocrInference.dispose();

    // Close streams
    await _weightController.close();
    await _liveController.close();
    await _lockController.close();
  }

  bool get isRunning => _isRunning;
  bool get isDisposed => _disposed;
}