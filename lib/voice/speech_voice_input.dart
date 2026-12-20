// VoiceInput backed by speech_to_text (PRD §7). The plugin binds its status
// and error listeners only on the first initialize(), so this one object
// routes every event to the session that is currently listening.

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'listen_session.dart';
import 'voice_input.dart';

class SpeechVoiceInput implements VoiceInput {
  SpeechVoiceInput({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialised = false;
  bool _unavailable = false;
  ListenSession? _session;

  @override
  bool get mayBeAvailable => !_unavailable;

  Future<bool> _ensureInitialised() async {
    if (_initialised) return true;
    try {
      // Asks for the microphone permission the first time (only on tap).
      _initialised = await _speech.initialize(
        onStatus: (s) => _session?.onStatus(s),
        onError: _onError,
      );
    } catch (_) {
      _initialised = false;
    }
    return _initialised;
  }

  void _onError(SpeechRecognitionError e) {
    if (ListenSession.isPermissionError(e.errorMsg)) _unavailable = true;
    _session?.onError(e.errorMsg, permanent: e.permanent);
  }

  @override
  Future<VoiceOutcome> listenOnce({
    required String localeId,
    void Function(String words)? onPartial,
  }) async {
    if (_unavailable) {
      return const VoiceOutcome.failed(
        'Voice is not available on this phone.',
        unavailable: true,
      );
    }
    if (!await _ensureInitialised()) {
      final allowed = await _safeHasPermission();
      _unavailable = true;
      return VoiceOutcome.failed(
        allowed
            ? 'Voice is not available on this phone.'
            : 'Microphone is not allowed. You can type the number instead.',
        unavailable: true,
      );
    }

    _session?.finishNow();
    final session = ListenSession(onPartial: onPartial);
    _session = session;

    final locale = await _pickLocale(localeId);
    try {
      await _speech.listen(
        onResult: (SpeechRecognitionResult r) =>
            session.onResult(r.recognizedWords, isFinal: r.finalResult),
        listenOptions: SpeechListenOptions(
          localeId: locale,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.confirmation,
          listenFor: const Duration(seconds: 12),
          pauseFor: const Duration(seconds: 3),
        ),
      );
    } catch (_) {
      session.onError('error_listen_failed', permanent: false);
    }

    // Safety net: never leave the sheet waiting forever.
    final outcome = await session.outcome.timeout(
      const Duration(seconds: 16),
      onTimeout: () {
        session.finishNow();
        return session.outcome;
      },
    );
    if (identical(_session, session)) _session = null;
    return outcome;
  }

  /// Uses the requested locale if the phone has it, else the closest
  /// English (India) / Hindi match, else the phone's default.
  Future<String?> _pickLocale(String wanted) async {
    try {
      final locales = await _speech.locales();
      String norm(String s) => s.replaceAll('-', '_').toLowerCase();
      final w = norm(wanted);
      for (final l in locales) {
        if (norm(l.localeId) == w) return l.localeId;
      }
      final lang = w.split('_').first;
      for (final l in locales) {
        if (norm(l.localeId).startsWith('${lang}_')) return l.localeId;
      }
    } catch (_) {}
    return null;
  }

  Future<bool> _safeHasPermission() async {
    try {
      return await _speech.hasPermission;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    final session = _session;
    try {
      await _speech.stop();
    } catch (_) {
      session?.finishNow();
    }
    // A final result may still arrive; the session waits briefly for it.
    session?.onStatus('notListening');
  }

  @override
  Future<void> cancel() async {
    _session?.finishNow();
    try {
      await _speech.cancel();
    } catch (_) {}
  }

  @override
  void dispose() {
    _session?.finishNow();
    _session = null;
    if (_initialised) {
      _speech.cancel().catchError((_) {});
    }
  }
}
