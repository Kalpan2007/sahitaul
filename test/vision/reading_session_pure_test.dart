// PRD §6.2.3 / §6.2.5: stable when 5 of the last 7 frames agree; if
// nothing is stable within 3 s, give up and offer the keypad.
import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/vision/digit_reader.dart';
import 'package:sahitaul/vision/reading_session.dart';

FrameReading seen(num grams) =>
    FrameReading(text: '$grams', grams: grams.toDouble(), minConfidence: 0.95);
FrameReading unsure() => const FrameReading(
  text: '11?0',
  grams: null,
  minConfidence: 0.4,
  note: 'unsure digit',
);
const nothing = FrameReading.unreadable('no digits found');

Duration ms(int v) => Duration(milliseconds: v);

void main() {
  test('5 agreeing frames out of 7 lock the value', () {
    final s = ReadingSession();
    var t = 0;
    for (final g in [1100.0, 1180, 1100, 1100, 1100]) {
      s.add(seen(g), ms(t += 200));
      expect(s.phase, SessionPhase.searching);
    }
    s.add(seen(1100), ms(t += 200));
    expect(s.phase, SessionPhase.stable);
    expect(s.stableGrams, 1100);
  });

  test('4 of 7 is not enough', () {
    final s = ReadingSession();
    var t = 0;
    for (final g in [1100.0, 1180, 1100, 1180, 1100, 1180, 1100]) {
      s.add(seen(g), ms(t += 100));
    }
    expect(s.phase, SessionPhase.searching);
    expect(s.describe(), contains('4 of 7'));
  });

  test('unsure frames do not vote but do count as frames', () {
    final s = ReadingSession();
    var t = 0;
    for (var i = 0; i < 5; i++) {
      s.add(seen(230), ms(t += 100));
    }
    expect(s.phase, SessionPhase.stable);
    final s2 = ReadingSession();
    t = 0;
    for (final f in [seen(230), unsure(), seen(230), unsure(), seen(230)]) {
      s2.add(f, ms(t += 100));
    }
    expect(s2.phase, SessionPhase.searching);
  });

  test('gives up 3 s after digits first appear without a stable value', () {
    final s = ReadingSession();
    s.add(nothing, ms(500)); // still aiming: no digits
    s.add(unsure(), ms(1000)); // digits seen from here
    s.add(seen(1100), ms(2000));
    s.add(seen(1180), ms(3000));
    expect(s.tick(ms(3900)), isFalse);
    expect(s.phase, SessionPhase.searching);
    expect(s.tick(ms(4000)), isTrue);
    expect(s.phase, SessionPhase.gaveUp);
  });

  // Found on the phone: pointing at a laptop touchpad, its edges came back
  // as digit boxes that matched no digit ("????"). That started the 3 s
  // limit and closed the camera while the user was still aiming.
  test('shapes that match no digit do not start the 3 s limit', () {
    final s = ReadingSession();
    const junk = FrameReading(
      text: null,
      grams: null,
      minConfidence: 0,
      digitBoxes: [(0, 0, 10, 20), (12, 0, 10, 20)],
      note: 'a digit did not match: ??',
    );
    s.add(junk, ms(500));
    s.add(junk, ms(1000));
    expect(s.tick(ms(4000)), isFalse);
    expect(s.tick(ms(7999)), isFalse);
    expect(s.tick(ms(8000)), isTrue);
    expect(s.phase, SessionPhase.gaveUp);
  });

  test('gives up when no digits are seen for 8 s', () {
    final s = ReadingSession();
    s.add(nothing, ms(1000));
    expect(s.tick(ms(7999)), isFalse);
    expect(s.tick(ms(8000)), isTrue);
    expect(s.phase, SessionPhase.gaveUp);
  });

  test('once stable, later frames and ticks change nothing', () {
    final s = ReadingSession();
    var t = 0;
    for (var i = 0; i < 5; i++) {
      s.add(seen(500), ms(t += 100));
    }
    expect(s.add(seen(900), ms(t += 100)), isFalse);
    expect(s.tick(ms(60000)), isFalse);
    expect(s.stableGrams, 500);
  });

  test('restart clears votes and timers', () {
    final s = ReadingSession();
    s.add(unsure(), ms(0));
    s.tick(ms(3000));
    expect(s.phase, SessionPhase.gaveUp);
    s.restart(ms(10000));
    expect(s.phase, SessionPhase.searching);
    expect(s.tick(ms(12000)), isFalse);
    expect(s.voter.frameCount, 0);
  });
}
