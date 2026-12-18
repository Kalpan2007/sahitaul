// lib/vision/frame_voter.dart
// 5-frame majority voter for stabilizing OCR readings.
// Sliding window of last 5 valid readings, locks when ≥3 match.

import 'dart:collection';

/// Result of frame voting
class FrameVoteResult {
  final double? stabilizedWeight; // grams, null if not confident
  final double? liveCandidate;    // current best guess
  final bool isLocked;            // true when ≥3 of 5 match
  final int matchCount;           // how many frames match the candidate
  final List<double> history;     // last 5 readings

  const FrameVoteResult({
    this.stabilizedWeight,
    this.liveCandidate,
    required this.isLocked,
    required this.matchCount,
    required this.history,
  });
}

/// 5-frame majority voter for OCR stabilization
class FrameVoter {
  static const int _windowSize = 5;
  static const int _lockThreshold = 3; // ≥3 matching frames to lock

  final Queue<double> _readings = Queue<double>();
  double? _lockedWeight;
  bool _isLocked = false;

  /// Add a new reading and get vote result
  FrameVoteResult vote(double reading) {
    // Add to sliding window
    _readings.add(reading);
    if (_readings.length > _windowSize) {
      _readings.removeFirst();
    }

    // If already locked, keep locked weight
    if (_isLocked && _lockedWeight != null) {
      return FrameVoteResult(
        stabilizedWeight: _lockedWeight,
        liveCandidate: reading,
        isLocked: true,
        matchCount: _windowSize,
        history: _readings.toList(),
      );
    }

    // Count frequency of each unique reading (with small tolerance)
    final tolerance = 1.0; // 1 gram tolerance for matching
    final counts = <double, int>{};

    for (final r in _readings) {
      bool matched = false;
      for (final key in counts.keys) {
        if ((r - key).abs() <= tolerance) {
          counts[key] = counts[key]! + 1;
          matched = true;
          break;
        }
      }
      if (!matched) {
        counts[r] = 1;
      }
    }

    // Find the reading with highest count
    double? bestCandidate;
    int bestCount = 0;

    for (final entry in counts.entries) {
      if (entry.value > bestCount) {
        bestCount = entry.value;
        bestCandidate = entry.key;
      }
    }

    final isLocked = bestCount >= _lockThreshold;

    if (isLocked && bestCandidate != null) {
      _lockedWeight = bestCandidate;
      _isLocked = true;
    }

    return FrameVoteResult(
      stabilizedWeight: isLocked ? bestCandidate : null,
      liveCandidate: bestCandidate,
      isLocked: isLocked,
      matchCount: bestCount,
      history: _readings.toList(),
    );
  }

  /// Reset the voter (e.g., when user taps keypad override)
  void reset() {
    _readings.clear();
    _lockedWeight = null;
    _isLocked = false;
  }

  /// Manually set a locked weight (from keypad entry)
  void setLockedWeight(double weight) {
    _lockedWeight = weight;
    _isLocked = true;
    _readings.clear();
    _readings.add(weight);
  }

  /// Check if currently locked
  bool get isLocked => _isLocked;

  /// Get current locked weight
  double? get lockedWeight => _lockedWeight;

  /// Get current history
  List<double> get history => _readings.toList();
}