// lib/providers/scan_provider.dart
// Provider for camera, voice, and frame voter state management

import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart';
import '../voice/voice_rate_service.dart';
import '../core/rate_parser.dart';

class ScanProvider extends ChangeNotifier {
  // Camera state
  List<CameraDescription> _cameras = [];
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isTorchOn = false;

  // Voice state
  VoiceRateService? _voiceService;
  Stream<String>? _voiceStream;
  RateParseResult? _lastParsedRate;
  String _lastTranscript = '';
  bool _isListening = false;

  // Frame voter state (stabilized weight)
  double? _stabilizedWeight;
  final List<double> _recentFrames = [];
  static const int _maxFrames = 5;

  // Getters
  List<CameraDescription> get cameras => _cameras;
  CameraController? get cameraController => _cameraController;
  bool get isCameraInitialized => _isCameraInitialized;
  bool get isTorchOn => _isTorchOn;

  RateParseResult? get lastParsedRate => _lastParsedRate;
  String get lastTranscript => _lastTranscript;
  bool get isListening => _isListening;

  double? get stabilizedWeight => _stabilizedWeight;

  /// Initialize cameras
  Future<void> initializeCameras() async {
    try {
      _cameras = await availableCameras();
      notifyListeners();
    } catch (e) {
      debugPrint('Camera initialization error: $e');
    }
  }

  /// Set camera controller
  void setCameraController(CameraController controller) {
    _cameraController = controller;
    _isCameraInitialized = controller.value.isInitialized;
    notifyListeners();
  }

  /// Toggle torch
  Future<void> toggleTorch() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    try {
      await _cameraController!.setFlashMode(
        _cameraController!.value.flashMode == FlashMode.torch
            ? FlashMode.off
            : FlashMode.torch,
      );
      _isTorchOn = !_isTorchOn;
      notifyListeners();
    } catch (e) {
      debugPrint('Torch toggle error: $e');
    }
  }

  /// Initialize voice service
  Future<bool> initializeVoice({String locale = 'en-IN'}) async {
    try {
      _voiceService = VoiceRateService();
      await _voiceService!.initialize(locale: locale);
      return true;
    } catch (e) {
      debugPrint('Voice initialization error: $e');
      return false;
    }
  }

  /// Start voice listening
  /// Returns a stream of transcript strings
  Stream<String> startListening({Duration timeout = const Duration(seconds: 5)}) {
    if (_voiceService == null) {
      return const Stream.empty();
    }

    _isListening = true;
    notifyListeners();

    // Start listening - this will emit events to the events stream
    _voiceService!.startListeningInternal(timeout: timeout);

    // Return transcript stream by listening to events and extracting transcripts
    _voiceStream = _voiceService!.events.map((event) {
      if (event is VoiceRatePartial) {
        _lastTranscript = event.transcript;
        _lastParsedRate = event.parsed;
        notifyListeners();
        return _lastTranscript;
      } else if (event is VoiceRateResult) {
        _lastTranscript = event.transcript;
        _lastParsedRate = event.parsed;
        _isListening = false;
        notifyListeners();
        return _lastTranscript;
      } else if (event is VoiceRateError) {
        _isListening = false;
        notifyListeners();
      }
      return _lastTranscript;
    }).where((s) => s.isNotEmpty);

    return _voiceStream!;
  }

  /// Stop voice listening
  Future<void> stopListening() async {
    await _voiceService?.stopListening();
    _isListening = false;
    notifyListeners();
  }

  /// Cancel voice listening
  Future<void> cancelListening() async {
    await _voiceService?.cancel();
    _isListening = false;
    notifyListeners();
  }

  /// Set voice locale
  Future<void> setVoiceLocale(String locale) async {
    await _voiceService?.setLocale(locale);
  }

  /// Add frame for voter stabilization
  void addFrame(double weight) {
    _recentFrames.add(weight);
    if (_recentFrames.length > _maxFrames) {
      _recentFrames.removeAt(0);
    }
    _updateStabilizedWeight();
  }

  /// Clear frames
  void clearFrames() {
    _recentFrames.clear();
    _stabilizedWeight = null;
    notifyListeners();
  }

  /// Update stabilized weight using median of recent frames
  void _updateStabilizedWeight() {
    if (_recentFrames.isEmpty) {
      _stabilizedWeight = null;
    } else {
      final sorted = List<double>.from(_recentFrames)..sort();
      final mid = sorted.length ~/ 2;
      _stabilizedWeight = sorted.length.isOdd
          ? sorted[mid]
          : (sorted[mid - 1] + sorted[mid]) / 2;
    }
    notifyListeners();
  }

  /// Dispose resources
  @override
  void dispose() {
    _cameraController?.dispose();
    _voiceService?.dispose();
    super.dispose();
  }
}