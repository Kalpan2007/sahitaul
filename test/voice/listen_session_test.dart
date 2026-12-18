// The old voice code lost the final words when the recogniser reported
// "notListening"/"done" before the final result (AUDIT voice cause 1).
// ListenSession must always end with the last words heard.
import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/voice/listen_session.dart';
import 'package:sahitaul/voice/voice_input.dart';

const grace = Duration(milliseconds: 40);

ListenSession newSession({void Function(String)? onPartial}) =>
    ListenSession(onPartial: onPartial, grace: grace);

Future<VoiceOutcome> settle(ListenSession s) =>
    s.outcome.timeout(const Duration(seconds: 2));

void main() {
  test('final result ends the session with its words', () async {
    final s = newSession();
    s.onResult('tamatar chalis', isFinal: false);
    s.onResult('tamatar chalis rupaye kilo', isFinal: true);
    expect((await settle(s)).words, 'tamatar chalis rupaye kilo');
  });

  test('status done before the final result keeps the last words', () async {
    final s = newSession();
    s.onResult('pyaz pachas', isFinal: false);
    s.onStatus('notListening');
    s.onStatus('done');
    expect((await settle(s)).words, 'pyaz pachas');
  });

  test('final result arriving just after notListening is used', () async {
    final s = newSession();
    s.onResult('aloo', isFinal: false);
    s.onStatus('notListening');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    s.onResult('aloo tees rupaye', isFinal: true);
    expect((await settle(s)).words, 'aloo tees rupaye');
  });

  test('notListening with no later events still completes', () async {
    final s = newSession();
    s.onResult('ek hazaar', isFinal: false);
    s.onStatus('notListening');
    expect((await settle(s)).words, 'ek hazaar');
  });

  test('stop keeps partial words', () async {
    final s = newSession();
    s.onResult('do sau', isFinal: false);
    s.finishNow();
    expect((await settle(s)).words, 'do sau');
  });

  test('no-match error with no words gives a friendly message', () async {
    final s = newSession();
    s.onError('error_no_match', permanent: false);
    final o = await settle(s);
    expect(o.hasWords, isFalse);
    expect(o.errorMessage, "Didn't catch that. Please try again.");
    expect(o.unavailable, isFalse);
  });

  test('error after words keeps the words', () async {
    final s = newSession();
    s.onResult('bhindi saath', isFinal: false);
    s.onError('error_speech_timeout', permanent: false);
    expect((await settle(s)).words, 'bhindi saath');
  });

  test('permission error marks voice unavailable', () async {
    final s = newSession();
    s.onError('error_permission', permanent: true);
    expect((await settle(s)).unavailable, isTrue);
  });

  test('partials are forwarded; events after the end are ignored', () async {
    final heard = <String>[];
    final s = newSession(onPartial: heard.add);
    s.onResult('gobi', isFinal: false);
    s.onResult('gobi bees', isFinal: true);
    s.onResult('something else', isFinal: true);
    expect((await settle(s)).words, 'gobi bees');
    expect(heard, ['gobi', 'gobi bees']);
  });
}
