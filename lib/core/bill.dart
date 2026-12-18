// Bill maths. Pure Dart: no Flutter imports. PRD §5.1.

import 'scale_check.dart' show roundTo;

enum BillError {
  weightNotPositive('WEIGHT_NOT_POSITIVE'),
  weightOutOfRange('WEIGHT_OUT_OF_RANGE'),
  rateNotPositive('RATE_NOT_POSITIVE');

  const BillError(this.code);
  final String code;

  String get message => switch (this) {
    BillError.weightNotPositive => 'Enter the weight.',
    BillError.weightOutOfRange => 'Weight must be 50 kg or less.',
    BillError.rateNotPositive => 'Enter the price per kg.',
  };
}

class BillResult {
  final double weightGrams;
  final double ratePerKg;
  final double? totalRupees;
  final BillError? error;

  const BillResult._(
    this.weightGrams,
    this.ratePerKg,
    this.totalRupees,
    this.error,
  );

  bool get isValid => error == null;

  /// The line under the total, e.g. `1.100 kg × ₹40/kg`.
  String get workingLine =>
      '${formatKg(weightGrams)} × ${formatRatePerKg(ratePerKg)}';
}

const double maxBillWeightGrams = 50000;

/// `weightGrams / 1000 × ratePerKg`, rounded to the paisa.
BillResult computeBill(double weightGrams, double ratePerKg) {
  BillError? error;
  if (weightGrams <= 0) {
    error = BillError.weightNotPositive;
  } else if (weightGrams > maxBillWeightGrams) {
    error = BillError.weightOutOfRange;
  } else if (ratePerKg <= 0) {
    error = BillError.rateNotPositive;
  }
  if (error != null) return BillResult._(weightGrams, ratePerKg, null, error);
  return BillResult._(
    weightGrams,
    ratePerKg,
    roundTo(weightGrams / 1000 * ratePerKg, 2),
    null,
  );
}

/// `₹44.00`
String formatRupees(double rupees) {
  final negative = rupees < 0;
  final text = '₹${_groupIndian(rupees.abs().toStringAsFixed(2))}';
  return negative ? '-$text' : text;
}

/// `1.100 kg`
String formatKg(double grams) => '${(grams / 1000).toStringAsFixed(3)} kg';

/// `₹40/kg`, or `₹42.50/kg` when there are paise.
String formatRatePerKg(double rate) => '${_rateText(rate)}/kg';

/// `1,100 g` for whole grams, `250.5 g` otherwise.
String formatGrams(double grams) {
  final whole = grams == grams.roundToDouble();
  final text = whole ? grams.toStringAsFixed(0) : grams.toStringAsFixed(1);
  return '${_groupIndian(text)} g';
}

String _rateText(double rate) {
  final whole = rate == rate.roundToDouble();
  return '₹${_groupIndian(whole ? rate.toStringAsFixed(0) : rate.toStringAsFixed(2))}';
}

/// Indian digit grouping: 1,23,456.00
String _groupIndian(String number) {
  final parts = number.split('.');
  var intPart = parts[0];
  final frac = parts.length > 1 ? '.${parts[1]}' : '';
  if (intPart.length <= 3) return '$intPart$frac';
  final last3 = intPart.substring(intPart.length - 3);
  var rest = intPart.substring(0, intPart.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${groups.join(',')},$last3$frac';
}
