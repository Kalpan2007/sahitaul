// One "listen for a short phrase" session. Pure Dart, no plugin imports,
// so the ending rules can be unit tested.
//
// The recogniser may report "notListening" or "done" before the final
// result arrives. The old code stopped accepting results at that point and
// lost the words (AUDIT voice cause 1). Here:
// - a final result ends the session with its words;
// - "done" ends it with the last words heard;
// - "notListening" waits a short grace period for a late final result,
//   then ends with the last words heard;
// - an error ends it, keeping any words already heard.

import 'dart:async';

import 'voice_input.dart';

class ListenSession {
  ListenSession({
    this.onPartial,
    this.grace = const Duration(milliseconds: 600),
  });

  final void Function(String words)? onPartial;
  final Duration grace;

  final _done = Completer<VoiceOutcome>();
  String _last = '';
  Timer? _graceTimer;

  Future<VoiceOutcome> get outcome => _done.future;
  bool get isFinished => _done.isCompleted;
  String get lastWords => _last;

  void onResult(String words, {required bool isFinal}) {
    if (isFinished) return;
    final w = words.trim();
    if (w.isNotEmpty) {
      _last = w;
      onPartial?.call(w);
    }
    if (isFinal) finishNow();
  }

  void onStatus(String status) {
    if (isFinished) return;
    switch (status) {
      case 'done':
        finishNow();
      case 'notListening':
        _graceTimer ??= Timer(grace, finishNow);
    }
  }

  void onError(String code, {required bool permanent}) {
    if (isFinished) return;
    if (_last.isNotEmpty) {
      finishNow();
      return;
    }
    _finish(
      VoiceOutcome.failed(
        messageForError(code),
        unavailable: isPermissionError(code),
      ),
    );
  }

  /// Ends now with the words heard so far (used for "Stop" and timeouts).
  void finishNow() {
    if (isFinished) return;
    _finish(
      _last.isNotEmpty
          ? VoiceOutcome.heard(_last)
          : const VoiceOutcome.failed(noWordsMessage),
    );
  }

  void _finish(VoiceOutcome o) {
    _graceTimer?.cancel();
    if (!_done.isCompleted) _done.complete(o);
  }

  static const noWordsMessage = "Didn't catch that. Please try again.";

  static bool isPermissionError(String code) => code.contains('permission');

  static String messageForError(String code) {
    if (isPermissionError(code)) {
      return 'Microphone is not allowed. You can type the number instead.';
    }
    if (code.contains('network')) {
      return 'Voice needs the speech service. Please type the number.';
    }
    return noWordsMessage;
  }
}
