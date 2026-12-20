// Scale check maths. Pure Dart: no Flutter imports. PRD §4.

/// Verdict colours. The UI must always show the word as well as the colour.
enum ScaleStatus {
  green('GREEN'),
  yellow('YELLOW'),
  red('RED');

  const ScaleStatus(this.code);

  /// Value stored in the database and used in fixtures.
  final String code;

  static ScaleStatus fromCode(String code) =>
      ScaleStatus.values.firstWhere((s) => s.code == code.toUpperCase());
}

/// Validation errors, checked in this order (PRD §4.2).
enum ScaleCheckError {
  phoneWeightOutOfRange('PHONE_WEIGHT_OUT_OF_RANGE'),
  readingNotPositive('READING_NOT_POSITIVE'),
  readingsInconsistent('READINGS_INCONSISTENT');

  const ScaleCheckError(this.code);
  final String code;

  String get message => switch (this) {
    ScaleCheckError.phoneWeightOutOfRange =>
      'Phone weight must be between 100 g and 400 g.',
    ScaleCheckError.readingNotPositive => 'Every reading must be more than 0.',
    ScaleCheckError.readingsInconsistent =>
      "These readings don't fit together. Please try again.",
  };
}

class ScaleCheckInput {
  /// Real weight of the phone with its current case, grams.
  final double phoneWeight;

  /// Scale display step, grams (1, 2, 5, 10 or 20).
  final double step;

  /// Reading with the phone alone.
  final double readingA;

  /// Reading with the goods alone.
  final double readingG;

  /// Reading with goods and phone together.
  final double readingT;

  /// Price for 1,000 g. Optional.
  final double? ratePerKg;

  const ScaleCheckInput({
    required this.phoneWeight,
    required this.step,
    required this.readingA,
    required this.readingG,
    required this.readingT,
    this.ratePerKg,
  });
}

class ScaleCheckResult {
  final ScaleCheckInput input;

  /// Set when the input failed validation. All other fields are then null.
  final ScaleCheckError? error;

  final ScaleStatus? status;

  /// Scale factor: 1.00 on a correct scale.
  final double? k;

  /// Fixed error in grams: 0 on a correct scale.
  final double? b;

  /// `T - G`: what the phone added to the reading.
  final double? added;

  /// About how much the goods really weigh (0.1 g). Null for YELLOW.
  final double? estimatedRealWeight;

  /// Rupees charged for weight that is not there (2 dp). Null for YELLOW or
  /// when no rate was given. Negative means the scale shows less.
  final double? overchargeRupees;

  /// Step too large for a reliable phone test (PRD §4.6).
  final bool largeStepWarning;

  const ScaleCheckResult._({
    required this.input,
    this.error,
    this.status,
    this.k,
    this.b,
    this.added,
    this.estimatedRealWeight,
    this.overchargeRupees,
    required this.largeStepWarning,
  });

  bool get isValid => error == null;

  /// `(k - 1) × 100`, rounded to 1 decimal place.
  double? get percentOff => k == null ? null : roundTo((k! - 1) * 100, 1);
}

const double scaleEps = 0.000001;
const double minPhoneWeight = 100;
const double maxPhoneWeight = 400;
const List<int> allowedSteps = [1, 2, 5, 10, 20];

/// PRD §4.6.
bool isLargeStep(double phoneWeight, double step) =>
    step >= 20 || (phoneWeight > 0 && step / phoneWeight > 0.08);

/// Rounds [value] to [places] decimal places, half away from zero.
double roundTo(double value, int places) {
  var factor = 1.0;
  for (var i = 0; i < places; i++) {
    factor *= 10;
  }
  // The small nudge stops binary noise (e.g. 3.8249999999) from rounding down.
  final nudge = value >= 0 ? 1e-9 : -1e-9;
  return (value * factor + nudge).roundToDouble() / factor;
}

/// Runs the scale check (PRD §4.2–4.5).
ScaleCheckResult scaleCheck(ScaleCheckInput input) {
  final p = input.phoneWeight;
  final d = input.step;
  final largeStep = isLargeStep(p, d);

  ScaleCheckResult fail(ScaleCheckError e) =>
      ScaleCheckResult._(input: input, error: e, largeStepWarning: largeStep);

  if (p < minPhoneWeight || p > maxPhoneWeight) {
    return fail(ScaleCheckError.phoneWeightOutOfRange);
  }
  if (input.readingA <= 0 || input.readingG <= 0 || input.readingT <= 0) {
    return fail(ScaleCheckError.readingNotPositive);
  }
  final added = input.readingT - input.readingG;
  if (added < 0.5 * p || added > 1.5 * p) {
    return fail(ScaleCheckError.readingsInconsistent);
  }

  final k = added / p;
  final b = input.readingA - added;
  final gainDiff = (added - p).abs();
  final offsetDiff = b.abs();

  final ScaleStatus status;
  if (gainDiff > 2 * d + scaleEps || offsetDiff > 3 * d + scaleEps) {
    status = ScaleStatus.red;
  } else if (gainDiff > d + scaleEps || offsetDiff > 1.5 * d + scaleEps) {
    status = ScaleStatus.yellow;
  } else {
    status = ScaleStatus.green;
  }

  final g = input.readingG;
  double? weight;
  switch (status) {
    case ScaleStatus.green:
      weight = g;
    case ScaleStatus.yellow:
      weight = null;
    case ScaleStatus.red:
      final raw = gainDiff <= d + scaleEps ? g - b : (g - b) / k;
      weight = raw < 0 ? 0 : raw;
  }

  double? overcharge;
  final rate = input.ratePerKg;
  if (weight != null && rate != null && rate > 0) {
    overcharge = status == ScaleStatus.green
        ? 0
        : roundTo((g - weight) / 1000 * rate, 2);
  }

  return ScaleCheckResult._(
    input: input,
    status: status,
    k: k,
    b: b,
    added: added,
    estimatedRealWeight: weight == null ? null : roundTo(weight, 1),
    overchargeRupees: overcharge,
    largeStepWarning: largeStep,
  );
}

// -----------------------------------------------------------------------------
// Second test (PRD §4.7)

/// How the final verdict was reached.
enum Confirmation {
  /// Only one test was needed (GREEN or YELLOW first time).
  single,

  /// RED twice in a row.
  confirmed,

  /// RED, then GREEN or YELLOW.
  disagreed,

  /// RED, and the user skipped the second test.
  notConfirmed,
}

class FinalVerdict {
  final ScaleStatus status;
  final Confirmation confirmation;

  /// The test whose numbers are shown (the second one when it exists).
  final ScaleCheckResult shown;
  final ScaleCheckResult first;
  final ScaleCheckResult? second;

  const FinalVerdict._(
    this.status,
    this.confirmation,
    this.shown,
    this.first,
    this.second,
  );

  /// Stored as `confirmed = 1` in the database.
  bool get isConfirmedRed => confirmation == Confirmation.confirmed;
}

/// True when a second test must be offered after [first].
bool needsSecondTest(ScaleCheckResult first) =>
    first.isValid && first.status == ScaleStatus.red;

/// Combines the first test with the optional second test.
/// Pass `second: null` when the user skipped the second test.
FinalVerdict combineTests(ScaleCheckResult first, {ScaleCheckResult? second}) {
  if (!first.isValid) {
    throw ArgumentError('First test has an error: ${first.error!.code}');
  }
  if (second != null && !second.isValid) {
    throw ArgumentError('Second test has an error: ${second.error!.code}');
  }
  if (first.status != ScaleStatus.red) {
    return FinalVerdict._(
      first.status!,
      Confirmation.single,
      first,
      first,
      null,
    );
  }
  if (second == null) {
    return FinalVerdict._(
      ScaleStatus.red,
      Confirmation.notConfirmed,
      first,
      first,
      null,
    );
  }
  if (second.status == ScaleStatus.red) {
    return FinalVerdict._(
      ScaleStatus.red,
      Confirmation.confirmed,
      second,
      first,
      second,
    );
  }
  return FinalVerdict._(
    ScaleStatus.yellow,
    Confirmation.disagreed,
    second,
    first,
    second,
  );
}

// -----------------------------------------------------------------------------
// Words (PRD §4.6–4.8)

class ScaleCheckText {
  ScaleCheckText._();

  static const largeStep =
      "This scale's step is too large for a reliable phone test.";
  static const repeatRed =
      'Unusual reading. Please repeat the test once to confirm.';
  static const disagreed = 'The two tests did not agree.';
  static const notConfirmed = 'not confirmed';
  static const showsLess = 'This scale shows less than the real weight.';

  /// Short verdict word shown with the colour.
  static String verdictWord(ScaleStatus status) => switch (status) {
    ScaleStatus.green => 'OK',
    ScaleStatus.yellow => 'Check again',
    ScaleStatus.red => 'Scale looks wrong',
  };

  /// Plain-language sentences built from the numbers (PRD §4.8).
  static List<String> explain(ScaleCheckResult r) {
    if (!r.isValid) return [r.error!.message];
    final p = r.input.phoneWeight;
    final d = r.input.step;
    final added = r.added!;
    final b = r.b!;
    final lines = <String>[];

    if (r.status == ScaleStatus.green) {
      lines.add(
        'Your phone added exactly its own weight. This scale looks right.',
      );
      return lines;
    }

    final gainOff = (added - p).abs() > d + scaleEps;
    final offsetOff = b.abs() > 1.5 * d + scaleEps;

    if (gainOff) {
      final pct = r.percentOff!.abs().toStringAsFixed(1);
      final word = added > p ? 'extra' : 'less';
      lines.add(
        'Your ${_g(p)} phone added ${_g(added)}, which is $pct% $word.',
      );
    }
    if (offsetOff) {
      lines.add(
        'With only your phone on it, the scale showed '
        '${_g(r.input.readingA)} instead of ${_g(p)}.',
      );
    }
    if (r.status == ScaleStatus.yellow && lines.isEmpty) {
      lines.add('The difference is small. It may be rounding.');
    }
    final over = r.overchargeRupees;
    if (over != null && over < 0) lines.add(showsLess);
    return lines;
  }

  static String _g(double grams) {
    final whole = grams == grams.roundToDouble();
    return '${whole ? grams.toStringAsFixed(0) : grams.toStringAsFixed(1)} g';
  }
}
