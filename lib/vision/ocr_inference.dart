// lib/vision/ocr_inference.dart
// Wrapper around flutter_litert for 7-segment digit OCR inference.
// Runs on background isolate per CLAUDE.md §4.4.

import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'dart:ui' as ui;

/// Input for OCR inference
class OCRInferenceInput {
  final Uint8List processedBitmap; // 64x64 grayscale normalized [0, 1]
  final int width;
  final int height;

  const OCRInferenceInput({
    required this.processedBitmap,
    required this.width,
    required this.height,
  });
}

/// Output from OCR inference
class OCRInferenceOutput {
  final String recognizedText; // e.g., "1.250" or "1250"
  final double weightGrams;
  final bool success;
  final String? error;
  final List<DigitPrediction> digitPredictions;

  const OCRInferenceOutput({
    required this.recognizedText,
    required this.weightGrams,
    required this.success,
    this.error,
    required this.digitPredictions,
  });
}

/// Individual digit prediction with confidence
class DigitPrediction {
  final String label; // "0"-"9" or "."
  final double confidence;
  final ui.Rect boundingBox; // Relative coordinates in the 64x64 input

  const DigitPrediction({
    required this.label,
    required this.confidence,
    required this.boundingBox,
  });
}

/// Isolate entry point for OCR inference
Future<void> ocrInferenceIsolateEntry(SendPort sendPort) async {
  final receivePort = ReceivePort();
  sendPort.send(receivePort.sendPort);

  // Load model and labels in isolate
  CompiledModel? model;
  List<String> labels = [];

  try {
    // Load model from asset
    final modelBuffer = await rootBundle.load('assets/models/seven_segment.tflite');
    // flutter_litert 4.5: CompiledModel.fromBuffer takes Uint8List, no CompiledModelConfig
    model = CompiledModel.fromBuffer(modelBuffer.buffer.asUint8List());

    // Load labels
    final labelsString = await rootBundle.loadString('assets/models/labels.txt');
    labels = labelsString.trim().split('\n');
  } catch (e) {
    sendPort.send({'error': 'Failed to load model: $e'});
    receivePort.close();
    return;
  }

  await for (final message in receivePort) {
    if (message is OCRInferenceInput) {
      final output = await _runInference(message, model!, labels);
      sendPort.send(output);
    } else if (message == 'dispose') {
      model?.close();
      receivePort.close();
      break;
    }
  }
}

/// Run inference on preprocessed bitmap
Future<OCRInferenceOutput> _runInference(
  OCRInferenceInput input,
  CompiledModel model,
  List<String> labels,
) async {
  try {
    // Prepare input tensor (1, 64, 64, 1) - NHWC format
    final inputData = Float32List.fromList(
      input.processedBitmap.map((b) => b / 255.0).toList(),
    );

    // In flutter_litert 4.5, use input/output tensors directly
    // Get input tensor at index 0 and set data
    final inputTensor = model.inputTensorAt(0);
    inputTensor.setData(inputData);

    // Run inference
    await model.run(inputTensors: [inputTensor]);

    // Get output tensor at index 0 and read data
    final outputTensor = model.outputTensorAt(0);
    final outputData = outputTensor.dataAsFloat32List();

    // Get predictions - shape should be [1, 11] for 11 classes
    final predictions = outputData;

    // Find top prediction
    double maxConf = 0;
    int maxIdx = 0;
    for (int i = 0; i < predictions.length; i++) {
      if (predictions[i] > maxConf) {
        maxConf = predictions[i];
        maxIdx = i;
      }
    }

    // For 7-segment display, we need to segment the display into individual digits
    // This is a simplified version - in production, use a proper segmentation approach
    // For now, assume the model classifies the entire display as one number
    // Real implementation would slide a window or use object detection

    // Simple approach: divide 64x64 into regions for each digit
    // 7-segment displays typically have 4-6 digits + decimal point
    final digitRegions = _getDigitRegions(input.width);
    final digitPredictions = <DigitPrediction>[];
    final recognizedDigits = <String>[];

    for (final region in digitRegions) {
      // Extract region and run inference
      // Note: This is a simplification. Real impl would crop and re-run or use detection model
      // For now, we'll simulate by using the same prediction for demonstration
      // In production: crop region -> resize -> run inference
      final regionPrediction = await _predictDigitInRegion(
        input.processedBitmap,
        input.width,
        input.height,
        region,
        model,
      );
      digitPredictions.add(regionPrediction);
      recognizedDigits.add(regionPrediction.label);
    }

    // Parse recognized digits into weight
    final recognizedText = recognizedDigits.join('');
    final weightGrams = _parseWeightFromDigits(recognizedText);

    return OCRInferenceOutput(
      recognizedText: recognizedText,
      weightGrams: weightGrams,
      success: true,
      digitPredictions: digitPredictions,
    );
  } catch (e) {
    return OCRInferenceOutput(
      recognizedText: '',
      weightGrams: 0,
      success: false,
      error: e.toString(),
      digitPredictions: [],
    );
  }
}

/// Define regions for each digit in the 64x64 input
List<ui.Rect> _getDigitRegions(int width) {
  // Assume 5 digits + 1 decimal point = 6 regions
  // Each region: ~10px wide with small gaps
  const numDigits = 6;
  const regionWidth = 10.0;
  const gap = 1.0;
  const startX = (64.0 - (numDigits * regionWidth + (numDigits - 1) * gap)) / 2;

  return List.generate(numDigits, (i) {
    final x = startX + i * (regionWidth + gap);
    return ui.Rect.fromLTWH(x, 8.0, regionWidth, 48.0);
  });
}

/// Predict digit in a specific region
Future<DigitPrediction> _predictDigitInRegion(
  Uint8List bitmap,
  int width,
  int height,
  ui.Rect region,
  CompiledModel model,
) async {
  // Crop region from bitmap
  final cropped = <double>[];
  for (int y = region.top.toInt(); y < (region.top + region.height).toInt(); y++) {
    for (int x = region.left.toInt(); x < (region.left + region.width).toInt(); x++) {
      if (x >= 0 && x < width && y >= 0 && y < height) {
        cropped.add(bitmap[y * width + x] / 255.0);
      } else {
        cropped.add(0.0);
      }
    }
  }

  // Resize cropped region to 64x64 for model input (simplified)
  // In production, use proper resize
  final resized = List.filled(64 * 64, 0.0);
  final scaleX = region.width / 64;
  final scaleY = region.height / 64;
  for (int y = 0; y < 64; y++) {
    for (int x = 0; x < 64; x++) {
      final srcX = (x * scaleX).round();
      final srcY = (y * scaleY).round();
      if (srcX < region.width && srcY < region.height) {
        resized[y * 64 + x] = cropped[srcY * region.width.toInt() + srcX];
      }
    }
  }

  // Run inference on this region
  final inputData = Float32List.fromList(resized);
  final inputTensor = model.inputTensorAt(0);
  inputTensor.setData(inputData);
  await model.run(inputTensors: [inputTensor]);
  final outputTensor = model.outputTensorAt(0);
  final predictions = outputTensor.dataAsFloat32List();

  // Find best prediction
  double maxConf = 0;
  int maxIdx = 0;
  for (int i = 0; i < predictions.length; i++) {
    if (predictions[i] > maxConf) {
      maxConf = predictions[i];
      maxIdx = i;
    }
  }

  final label = maxIdx < 10 ? maxIdx.toString() : '.';

  return DigitPrediction(
    label: label,
    confidence: maxConf,
    boundingBox: region,
  );
}

/// Parse weight from recognized digit string
/// Handles both "1.250" (kg with 3 decimals = 1250g) and "1250" (grams)
double _parseWeightFromDigits(String digits) {
  // Remove any non-digit, non-dot characters
  final clean = digits.replaceAll(RegExp(r'[^0-9.]'), '');

  if (clean.isEmpty) return 0;

  // Count decimal places
  final parts = clean.split('.');
  if (parts.length == 2 && parts[1].length == 3) {
    // 3 decimal places -> treat as kg (e.g., 1.250 = 1250g)
    return double.parse(clean) * 1000;
  } else if (parts.length == 2) {
    // Other decimal places -> treat as grams with decimal
    return double.parse(clean);
  } else {
    // No decimal -> treat as grams
    return double.parse(clean);
  }
}

/// High-level controller for OCR inference isolate
class OCRInference {
  Isolate? _isolate;
  SendPort? _isolateSendPort;
  ReceivePort? _receivePort;
  bool _initialized = false;

  /// Initialize the background isolate
  Future<void> initialize() async {
    if (_initialized) return;

    _receivePort = ReceivePort();
    _isolate = await Isolate.spawn(ocrInferenceIsolateEntry, _receivePort!.sendPort);

    // Wait for the isolate to send back its send port
    final result = await _receivePort!.first;
    if (result is Map && result.containsKey('error')) {
      throw Exception(result['error']);
    }
    _isolateSendPort = result as SendPort;
    _initialized = true;
  }

  /// Run OCR inference on processed bitmap
  Future<OCRInferenceOutput> runInference(OCRInferenceInput input) async {
    if (!_initialized || _isolateSendPort == null) {
      throw StateError('OCRInference not initialized');
    }

    final responsePort = ReceivePort();
    _isolateSendPort!.send(input);

    final result = await responsePort.first;
    responsePort.close();

    if (result is OCRInferenceOutput) {
      return result;
    } else if (result is Map && result.containsKey('error')) {
      throw Exception(result['error']);
    } else {
      throw Exception('Unexpected response from OCR inference: $result');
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