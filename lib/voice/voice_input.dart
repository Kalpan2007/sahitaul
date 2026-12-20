// Voice input interface. The app uses SpeechVoiceInput (speech_to_text);
// widget tests use FakeVoiceInput. No parsing here: the heard text is shown
// to the user, can be edited, and is parsed by lib/core.

class VoiceOutcome {
  /// The final words heard, or null if nothing usable was heard.
  final String? words;

  /// A short message for the user when listening failed.
  final String? errorMessage;

  /// True when speech can never work on this phone (no recogniser, or the
  /// microphone permission was denied). The mic button is then hidden.
  final bool unavailable;

  const VoiceOutcome.heard(String this.words)
    : errorMessage = null,
      unavailable = false;

  const VoiceOutcome.failed(this.errorMessage, {this.unavailable = false})
    : words = null;

  bool get hasWords => words != null && words!.trim().isNotEmpty;
}

abstract class VoiceInput {
  /// False once we know speech will not work, so the UI hides the mic.
  bool get mayBeAvailable;

  /// Listens for one short phrase. [onPartial] receives words as they are
  /// recognised. Completes when the phrase ends, [stop] is called, or on
  /// error. Asks for the microphone permission the first time.
  Future<VoiceOutcome> listenOnce({
    required String localeId,
    void Function(String words)? onPartial,
  });

  /// Ends listening early and keeps what was heard so far.
  Future<void> stop();

  Future<void> cancel();

  void dispose();
}

/// Scripted voice input for tests.
class FakeVoiceInput implements VoiceInput {
  FakeVoiceInput(this.replies, {this.available = true});

  /// Replies returned by successive [listenOnce] calls (last one repeats).
  final List<String> replies;
  final bool available;
  int _calls = 0;
  final List<String> localesUsed = [];

  @override
  bool get mayBeAvailable => available;

  @override
  Future<VoiceOutcome> listenOnce({
    required String localeId,
    void Function(String words)? onPartial,
  }) async {
    localesUsed.add(localeId);
    if (!available) {
      return const VoiceOutcome.failed(
        'Voice is not available on this phone.',
        unavailable: true,
      );
    }
    final reply =
        replies[_calls < replies.length ? _calls : replies.length - 1];
    _calls++;
    onPartial?.call(reply);
    return VoiceOutcome.heard(reply);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}

  @override
  void dispose() {}
}
