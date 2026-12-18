// lib/voice/voice_rate_service.dart
// Speech-to-Rate pipeline wrapping speech_to_text ^7.5.0
// Supports en-IN and hi-IN locales with partial results streaming

import 'dart:async';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/rate_parser.dart';

/// Events emitted by the voice rate service
sealed class VoiceRateEvent {
  const VoiceRateEvent();
}

/// Partial transcript received during listening
class VoiceRatePartial extends VoiceRateEvent {
  final String transcript;
  final RateParseResult? parsed;

  const VoiceRatePartial({required this.transcript, this.parsed});
}

/// Final result when listening completes successfully
class VoiceRateResult extends VoiceRateEvent {
  final String transcript;
  final RateParseResult parsed;

  const VoiceRateResult({required this.transcript, required this.parsed});
}

/// Error event (permission denied, timeout, recognition error, etc.)
class VoiceRateError extends VoiceRateEvent {
  final String message;
  final VoiceErrorCode code;

  const VoiceRateError({required this.message, required this.code});
}

/// Error codes for handling different failure modes
enum VoiceErrorCode {
  permissionDenied,
  permissionPermanentlyDenied,
  speechUnavailable,
  timeout,
  recognitionError,
  cancelled,
  localeUnsupported,
}

/// Voice rate service for speech-to-text with rate parsing
class VoiceRateService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final StreamController<VoiceRateEvent> _events = StreamController<VoiceRateEvent>.broadcast();
  Timer? _timeoutTimer;
  bool _isListening = false;
  String _currentLocale = 'en-IN';
  bool _disposed = false;
  Completer<void>? _initializationCompleter;

  /// Stream of voice rate events (partial results, final result, errors)
  Stream<VoiceRateEvent> get events => _events.stream;

  /// Current locale (en-IN or hi-IN)
  String get currentLocale => _currentLocale;

  /// Whether currently listening
  bool get isListening => _isListening;

  /// Whether the service has been disposed
  bool get isDisposed => _disposed;

  /// Initialize the speech recognition service
  /// Requests microphone permission and initializes SpeechToText
  Future<void> initialize({String locale = 'en-IN'}) async {
    if (_disposed) return;

    // Don't re-initialize if already initialized
    if (_initializationCompleter != null) {
      return _initializationCompleter!.future;
    }

    _initializationCompleter = Completer<void>();

    try {
      // Request microphone permission
      final permissionStatus = await Permission.microphone.request();

      if (permissionStatus.isPermanentlyDenied) {
        _events.add(const VoiceRateError(
          message: 'Microphone permission permanently denied. Enable in settings.',
          code: VoiceErrorCode.permissionPermanentlyDenied,
        ));
        _initializationCompleter!.complete();
        return;
      }

      if (permissionStatus.isDenied) {
        _events.add(const VoiceRateError(
          message: 'Microphone permission denied.',
          code: VoiceErrorCode.permissionDenied,
        ));
        _initializationCompleter!.complete();
        return;
      }

      // Initialize SpeechToText
      final available = await _speech.initialize(
        onError: (error) => _onSpeechError(error),
        onStatus: (status) => _onSpeechStatus(status),
      );

      if (!available) {
        _events.add(const VoiceRateError(
          message: 'Speech recognition not available on this device.',
          code: VoiceErrorCode.speechUnavailable,
        ));
        _initializationCompleter!.complete();
        return;
      }

      // Set locale
      await setLocale(locale);

      _initializationCompleter!.complete();
    } catch (e) {
      _events.add(VoiceRateError(
        message: 'Initialization failed: $e',
        code: VoiceErrorCode.recognitionError,
      ));
      _initializationCompleter!.complete();
    }
  }

  /// Start listening for speech input
  /// Returns a stream of partial transcripts, ending with a final result or error
  /// Listens for up to [timeout] (default 5 seconds)
  Stream<String> startListening({Duration timeout = const Duration(seconds: 5)}) {
    final controller = StreamController<String>.broadcast();

    if (_disposed) {
      controller.addError(StateError('Service disposed'));
      controller.close();
      return controller.stream;
    }

    if (_isListening) {
      controller.addError(StateError('Already listening'));
      controller.close();
      return controller.stream;
    }

    // Subscribe to events and forward partial transcripts
    final subscription = _events.stream.listen((event) {
      if (!_disposed && !controller.isClosed) {
        if (event is VoiceRatePartial) {
          controller.add(event.transcript);
        } else if (event is VoiceRateResult) {
          controller.add(event.transcript);
          controller.close();
        } else if (event is VoiceRateError) {
          controller.addError(event);
          controller.close();
        }
      }
    });

    _startListeningInternal(timeout: timeout);

    // Clean up subscription when stream is cancelled
    controller.onCancel = () {
      subscription.cancel();
      stopListening();
    };

    return controller.stream;
  }

  /// Start listening for voice input with timeout
  /// Emits events to the events stream
  void startListeningInternal({required Duration timeout}) {
    // Prevent double start
    if (_isListening) return;
    _startListeningInternal(timeout: timeout);
  }

  /// Internal method to start the speech recognition
  void _startListeningInternal({required Duration timeout}) {
    _isListening = true;

    // Set up timeout
    _timeoutTimer = Timer(timeout, () {
      if (_isListening) {
        _handleTimeout();
      }
    });

    _speech.listen(
      onResult: (result) => _onSpeechResult(result),
      listenOptions: stt.SpeechListenOptions(
        partialResults: true,
        listenMode: stt.ListenMode.dictation,
        localeId: _currentLocale,
        cancelOnError: false,
      ),
    );
  }

  /// Handle speech recognition result
  void _onSpeechResult(SpeechRecognitionResult result) {
    if (_disposed || !_isListening) return;

    final transcript = result.recognizedWords;
    final parsed = RateParser.parse(transcript);

    if (result.finalResult) {
      // Final result - stop listening
      _stopListeningInternal();
      _events.add(VoiceRateResult(transcript: transcript, parsed: parsed));
    } else {
      // Partial result
      _events.add(VoiceRatePartial(transcript: transcript, parsed: parsed));
    }
  }

  /// Handle speech recognition error
  void _onSpeechError(SpeechRecognitionError error) {
    if (_disposed) return;

    _stopListeningInternal();

    VoiceErrorCode code;
    String message;

    switch (error.errorMsg) {
      case 'error_no_match':
        code = VoiceErrorCode.recognitionError;
        message = 'Could not understand. Please try again.';
        break;
      case 'error_audio':
        code = VoiceErrorCode.recognitionError;
        message = 'Audio error. Please check microphone.';
        break;
      case 'error_network':
        code = VoiceErrorCode.recognitionError;
        message = 'Network error. Offline mode may be limited.';
        break;
      case 'error_not_allowed':
      case 'error_permission_not_granted':
        code = VoiceErrorCode.permissionDenied;
        message = 'Microphone permission denied.';
        break;
      case 'error_service_not_allowed':
        code = VoiceErrorCode.speechUnavailable;
        message = 'Speech service not allowed.';
        break;
      case 'error_language_not_supported':
        code = VoiceErrorCode.localeUnsupported;
        message = 'Language not supported: $_currentLocale';
        break;
      default:
        code = VoiceErrorCode.recognitionError;
        message = 'Recognition error: ${error.errorMsg}';
    }

    _events.add(VoiceRateError(message: message, code: code));
  }

  /// Handle speech recognition status changes
  void _onSpeechStatus(String status) {
    if (_disposed) return;

    switch (status) {
      case 'notListening':
        if (_isListening) {
          _stopListeningInternal();
        }
        break;
      case 'done':
        _stopListeningInternal();
        break;
    }
  }

  /// Handle timeout - emit last partial result and stop
  void _handleTimeout() {
    if (!_isListening) return;

    _stopListeningInternal();
    _events.add(const VoiceRateError(
      message: 'Listening timed out. Tap to try again.',
      code: VoiceErrorCode.timeout,
    ));
  }

  /// Stop listening (cleanly)
  Future<void> stopListening() async {
    _stopListeningInternal();
  }

  /// Internal stop method
  void _stopListeningInternal() {
    _timeoutTimer?.cancel();
    _timeoutTimer = null;

    if (_isListening) {
      _isListening = false;
      _speech.stop();
    }
  }

  /// Cancel any ongoing session immediately
  Future<void> cancel() async {
    _stopListeningInternal();
    _events.add(const VoiceRateError(
      message: 'Cancelled',
      code: VoiceErrorCode.cancelled,
    ));
  }

  /// Check if speech recognition is available
  Future<bool> isAvailable() async {
    return await _speech.initialize();
  }

  /// Set locale (en-IN or hi-IN)
  Future<void> setLocale(String locale) async {
    if (_disposed) return;

    final normalizedLocale = locale.toLowerCase();
    if (normalizedLocale != 'en-in' && normalizedLocale != 'hi-in') {
      _events.add(VoiceRateError(
        message: 'Unsupported locale: $locale. Use en-IN or hi-IN.',
        code: VoiceErrorCode.localeUnsupported,
      ));
      return;
    }

    _currentLocale = normalizedLocale;

    // If currently listening, restart with new locale
    if (_isListening) {
      _speech.stop();
      await Future.delayed(const Duration(milliseconds: 100));
      _speech.listen(
        onResult: (result) => _onSpeechResult(result),
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
          listenMode: stt.ListenMode.dictation,
          localeId: _currentLocale,
          cancelOnError: false,
        ),
      );
    }
  }

  /// Dispose of resources
  void dispose() {
    if (_disposed) return;

    _disposed = true;
    _stopListeningInternal();
    _speech.stop();
    _events.close();
  }
}