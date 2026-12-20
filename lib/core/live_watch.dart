// Live Watch: checks on the stream of stable camera readings.
// Pure Dart: no Flutter imports. PRD §8.
//
// It never accuses the shop. It only asks the user to check again.

enum LiveWatchWarning {
  /// P2: the first steady reading, before goods were placed, was not 0.
  notStartedAtZero('The scale did not start at 0.'),

  /// P2: the display has not been steady for 1 second yet.
  stillChanging('Wait, the reading is still changing.'),

  /// P3: the display moved by 2 steps or more within 3 s of settling.
  changedAfterSettled(
    'The reading changed after it settled. Ask to weigh again.',
  );

  const LiveWatchWarning(this.message);
  final String message;
}

class LiveWatch {
  LiveWatch({
    required this.stepGrams,
    this.steadyMs = 1000,
    this.settleWindowMs = 3000,
  });

  final double stepGrams;

  /// How long a value must stay the same to count as steady.
  final int steadyMs;

  /// How long after acceptance a jump still raises a warning.
  final int settleWindowMs;

  double? _runValue;
  int _runStartMs = 0;

  double? _startGrams;
  double? _accepted;
  int? _acceptedAtMs;
  int? _goodsChangedAtMs;
  final Set<LiveWatchWarning> _sticky = {};

  /// True once the scale has shown 0 steadily before any goods.
  bool get startedAtZero => _startGrams == 0;

  /// The first steady reading of the session (the empty scale).
  double? get startGrams => _startGrams;

  /// The goods reading, once steady for [steadyMs].
  double? get acceptedGrams => _accepted;

  /// The latest value shown on the display.
  double? get currentGrams => _runValue;

  bool get isStillChanging {
    final v = _runValue;
    if (v == null || v == 0) return false;
    if (_startGrams == null) return true;
    if (v == _startGrams) return false;
    return _accepted != v;
  }

  Set<LiveWatchWarning> get warnings => {
    ..._sticky,
    if (isStillChanging) LiveWatchWarning.stillChanging,
  };

  void addReading(int tMs, double grams) {
    if (_runValue != grams) {
      _onChange(tMs, grams);
      _runValue = grams;
      _runStartMs = tMs;
    }
    if (tMs - _runStartMs < steadyMs) return;

    // The value has been steady for at least steadyMs.
    if (_startGrams == null) {
      _startGrams = grams;
      if (grams != 0) _sticky.add(LiveWatchWarning.notStartedAtZero);
      return;
    }
    // The empty-scale value (0, or the wrong start value) is not goods.
    if (grams == 0 || grams == _startGrams) return;
    if (_accepted == null) {
      _accepted = grams;
      _acceptedAtMs = tMs;
    }
  }

  /// The user tapped "Goods changed": the next steady value is a new reading.
  void markGoodsChanged(int tMs) {
    _goodsChangedAtMs = tMs;
    _accepted = null;
    _acceptedAtMs = null;
    _sticky.remove(LiveWatchWarning.changedAfterSettled);
  }

  void reset() {
    _runValue = null;
    _startGrams = null;
    _accepted = null;
    _acceptedAtMs = null;
    _goodsChangedAtMs = null;
    _sticky.clear();
  }

  void _onChange(int tMs, double newValue) {
    final accepted = _accepted;
    final at = _acceptedAtMs;
    if (accepted == null || at == null) return;
    if (tMs - at > settleWindowMs) return;
    final tapped = _goodsChangedAtMs != null && _goodsChangedAtMs! >= at;
    if (tapped) return;
    if ((newValue - accepted).abs() >= 2 * stepGrams - 1e-9) {
      _sticky.add(LiveWatchWarning.changedAfterSettled);
    }
  }
}
