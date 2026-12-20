// The rules of one camera reading, separate from the camera so they can be
// tested: vote over recent frames (PRD §6.2.3) and give up when nothing is
// stable in time (PRD §6.2.5). Pure Dart.

import '../core/stable_reading.dart';
import 'digit_reader.dart';

enum SessionPhase { searching, stable, gaveUp }

class ReadingSession {
  ReadingSession({
    int window = 7,
    int needed = 5,
    this.stableWithin = const Duration(seconds: 3),
    this.noDigitsWithin = const Duration(seconds: 8),
  }) : voter = StableReadingVoter(window: window, needed: needed);

  final StableReadingVoter voter;

  /// Time allowed after digits first appear (PRD: 3 seconds).
  final Duration stableWithin;

  /// Time allowed when no digits are seen at all (still aiming).
  final Duration noDigitsWithin;

  SessionPhase phase = SessionPhase.searching;
  double? stableGrams;
  FrameReading? last;
  Duration _start = Duration.zero;
  Duration? _digitsSince;

  /// Adds one frame read at [t]. Returns true when [phase] changed.
  bool add(FrameReading reading, Duration t) {
    if (phase != SessionPhase.searching) return false;
    last = reading;
    // Digits count as seen only when every one was read. Shapes that match
    // no digit (a touchpad, buttons) mean the user is still aiming.
    if (reading.text != null) {
      _digitsSince ??= t;
    }
    final stable = voter.add(reading.grams);
    if (stable != null) {
      stableGrams = stable;
      phase = SessionPhase.stable;
      return true;
    }
    return tick(t);
  }

  /// Checks the time limits. Returns true when [phase] changed.
  bool tick(Duration t) {
    if (phase != SessionPhase.searching) return false;
    final since = _digitsSince;
    final late = since != null
        ? t - since >= stableWithin
        : t - _start >= noDigitsWithin;
    if (late) {
      phase = SessionPhase.gaveUp;
      return true;
    }
    return false;
  }

  void restart(Duration t) {
    voter.reset();
    phase = SessionPhase.searching;
    stableGrams = null;
    last = null;
    _start = t;
    _digitsSince = null;
  }

  String describe() => voter.describe();
}
