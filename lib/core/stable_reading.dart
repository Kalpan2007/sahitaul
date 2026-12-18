// Voting across recent frame readings. Pure Dart: no Flutter imports.
// PRD §6.2.3: keep the last 7 readings; a value is stable when at least 5 of
// the 7 agree. Unreadable frames (null) take a slot but never agree.

class StableReadingVoter {
  StableReadingVoter({this.window = 7, this.needed = 5});

  final int window;
  final int needed;
  final List<double?> _frames = [];

  /// Adds one frame's reading (`null` = unreadable) and returns the stable
  /// value, if any.
  double? add(double? grams) {
    _frames.add(grams);
    if (_frames.length > window) _frames.removeAt(0);
    return stableValue;
  }

  void reset() => _frames.clear();

  int get frameCount => _frames.length;

  List<double?> get frames => List.unmodifiable(_frames);

  /// The most common readable value in the window.
  double? get bestValue => _best().$1;

  /// How many frames in the window agree with [bestValue].
  int get bestCount => _best().$2;

  double? get stableValue {
    final (value, count) = _best();
    return count >= needed ? value : null;
  }

  /// e.g. "5 of 7 agree (1100)" for the debug overlay.
  String describe() {
    final (value, count) = _best();
    final shown = value == null
        ? '–'
        : (value == value.roundToDouble()
              ? value.toStringAsFixed(0)
              : value.toString());
    return '$count of $window agree ($shown)';
  }

  (double?, int) _best() {
    double? bestValue;
    var bestCount = 0;
    for (final f in _frames) {
      if (f == null) continue;
      final c = _frames.where((x) => x != null && (x - f).abs() < 1e-6).length;
      if (c > bestCount) {
        bestCount = c;
        bestValue = f;
      }
    }
    return (bestValue, bestCount);
  }
}
