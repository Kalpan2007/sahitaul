// TESTING.md §3.5 — fake reading streams with timestamps.
import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/live_watch.dart';

/// Feeds [value] every 200 ms from [fromMs] up to (not including) [toMs].
void hold(LiveWatch w, double value, int fromMs, int toMs) {
  for (var t = fromMs; t < toMs; t += 200) {
    w.addReading(t, value);
  }
}

void main() {
  test('0 for 1.2 s, then 1,100 steady → starts at zero, accepts 1,100', () {
    final w = LiveWatch(stepGrams: 5);
    hold(w, 0, 0, 1400);
    expect(w.startedAtZero, isTrue);
    hold(w, 1100, 1400, 2200);
    expect(w.acceptedGrams, isNull, reason: 'not yet steady for 1 s');
    hold(w, 1100, 2200, 2800);
    expect(w.acceptedGrams, 1100);
    expect(w.warnings, isEmpty);
  });

  test('50 for 2 s, then 1,150 → "The scale did not start at 0"', () {
    final w = LiveWatch(stepGrams: 5);
    hold(w, 50, 0, 2000);
    hold(w, 1150, 2000, 3400);
    expect(w.warnings, contains(LiveWatchWarning.notStartedAtZero));
    expect(
      LiveWatchWarning.notStartedAtZero.message,
      'The scale did not start at 0.',
    );
    expect(w.warnings, isNot(contains(LiveWatchWarning.changedAfterSettled)));
  });

  test('1,080, 1,100, 1,090, 1,100 every 0.2 s → not accepted', () {
    final w = LiveWatch(stepGrams: 5);
    hold(w, 0, 0, 1200);
    const values = [1080.0, 1100.0, 1090.0, 1100.0];
    for (var i = 0; i < 20; i++) {
      w.addReading(1200 + i * 200, values[i % 4]);
    }
    expect(w.acceptedGrams, isNull);
    expect(w.isStillChanging, isTrue);
    expect(
      LiveWatchWarning.stillChanging.message,
      'Wait, the reading is still changing.',
    );
    expect(w.warnings, contains(LiveWatchWarning.stillChanging));
  });

  test('1,100 accepted, then 1,200 after 1 s, no tap → changed warning', () {
    final w = LiveWatch(stepGrams: 5);
    hold(w, 0, 0, 1200);
    hold(w, 1100, 1200, 2400); // accepted at 2200
    expect(w.acceptedGrams, 1100);
    hold(w, 1200, 3200, 3600);
    expect(w.warnings, contains(LiveWatchWarning.changedAfterSettled));
    expect(
      LiveWatchWarning.changedAfterSettled.message,
      'The reading changed after it settled. Ask to weigh again.',
    );
  });

  test('same as above, but user tapped "Goods changed" → no warning', () {
    final w = LiveWatch(stepGrams: 5);
    hold(w, 0, 0, 1200);
    hold(w, 1100, 1200, 2400);
    w.markGoodsChanged(3000);
    hold(w, 1200, 3200, 4400);
    expect(w.warnings, isEmpty);
    expect(w.acceptedGrams, 1200);
  });

  test('a change of less than 2 steps is not a warning', () {
    final w = LiveWatch(stepGrams: 5);
    hold(w, 0, 0, 1200);
    hold(w, 1100, 1200, 2400);
    hold(w, 1105, 2600, 3000);
    expect(w.warnings, isNot(contains(LiveWatchWarning.changedAfterSettled)));
  });

  test('a change more than 3 s after settling is not a warning', () {
    final w = LiveWatch(stepGrams: 5);
    hold(w, 0, 0, 1200);
    hold(w, 1100, 1200, 2400); // accepted at 2200
    hold(w, 1100, 2400, 5400);
    hold(w, 1200, 5400, 5800);
    expect(w.warnings, isNot(contains(LiveWatchWarning.changedAfterSettled)));
  });
}
