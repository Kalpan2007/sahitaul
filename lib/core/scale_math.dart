// lib/core/scale_math.dart
// Pure Dart — no Flutter imports. Formulas locked to PRD.md §2.2–2.3 and ARCHITECTURE.md §2.1.

import 'dart:math';

/// Immutable inputs for a scale check
class ScaleCheckInput {
  final double P;           // phone weight with case (g), e.g. 210.0
  final double d;           // scale step size (g): 1, 2, 5, 10, 20
  final double A;           // reading: phone alone
  final double G;           // reading: goods alone
  final double T;           // reading: phone + goods together
  final double ratePerKg;   // ₹ per 1000g (can be 0 if unknown)

  const ScaleCheckInput({
    required this.P,
    required this.d,
    required this.A,
    required this.G,
    required this.T,
    required this.ratePerKg,
  });
}

/// Result of the scale check
class ScaleCheckResult {
  final double k;                // (T - G) / P
  final double b;                // A - (T - G)
  final double W;                // estimated real weight of goods
  final double overcharge;       // ₹
  final ScaleStatus status;      // GREEN / YELLOW / RED
  final bool requiresConfirmation; // true on first RED
  final String explanation;      // plain-language sentence

  const ScaleCheckResult({
    required this.k,
    required this.b,
    required this.W,
    required this.overcharge,
    required this.status,
    required this.requiresConfirmation,
    required this.explanation,
  });
}

enum ScaleStatus { green, yellow, red }

/// Core engine — stateless, pure functions
class ScaleMath {
  // Guard limit multiplier (can be tuned; default 1.0 from simulation)
  static const double factorLimitMultiplier = 1.0;

  /// Runs the full scale check algorithm per PRD §2.2–2.3
  static ScaleCheckResult check(ScaleCheckInput input) {
    // 1. Compute k, b
    final addedWeight = input.T - input.G;
    final k = addedWeight / input.P;
    final b = input.A - addedWeight;

    // 2. Limits from rounding (PRD §2.3)
    final factorError = (k - 1.0).abs();
    final factorLimit = input.d / input.P;

    final fixedError = b.abs();
    final fixedLimit = 1.5 * input.d;

    // 3. Apply threshold-rigged guard (PRD §2.2)
    // If |k-1| > factor_limit, k triggered at heavy load (G+P)
    // W = max(0, (G - b) / k) when factor error exceeds limit
    double W;
    if (factorError <= factorLimit) {
      W = (input.G - b).clamp(0.0, double.infinity);
    } else {
      W = ((input.G - b) / k).clamp(0.0, double.infinity);
    }

    // 4. Overcharge (PRD §2.2)
    final overcharge = ((input.G - W) / 1000.0) * input.ratePerKg;

    // 5. Decision rule (PRD §2.3)
    ScaleStatus status;
    bool requiresConfirmation = false;
    if (factorError > 2.0 * factorLimit || fixedError > 2.0 * fixedLimit) {
      status = ScaleStatus.red;
      requiresConfirmation = true; // first RED needs 2nd test
    } else if (factorError > factorLimit || fixedError > fixedLimit) {
      status = ScaleStatus.yellow;
    } else {
      status = ScaleStatus.green;
    }

    // 6. Explanation sentence (human-readable)
    final pct = ((k - 1.0) * 100).toStringAsFixed(1);
    final bStr = b.toStringAsFixed(1);
    final explanation = 'Adding your ${input.P.toStringAsFixed(0)} g phone increased the reading by '
        '${addedWeight.toStringAsFixed(1)} g (${pct}%). Fixed offset: ${bStr} g.';

    return ScaleCheckResult(
      k: k,
      b: b,
      W: W,
      overcharge: overcharge,
      status: status,
      requiresConfirmation: requiresConfirmation,
      explanation: explanation,
    );
  }

  /// Large-step warning (PRD §2.3)
  /// Returns true if the scale's step size is too large for a reliable phone-weight test
  static bool largeStepWarning(double P, double d) {
    return d >= 20 || (d / P) > 0.08;
  }
}