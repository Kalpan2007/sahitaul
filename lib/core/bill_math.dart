// lib/core/bill_math.dart
// Pure Dart — no Flutter imports. Formula locked to PRD.md §2.4.

/// Bill calculation engine — stateless, pure functions
class BillMath {
  /// Calculates total amount from weight and rate per kg
  /// PRD §2.4: total_amount = (weight_grams / 1000.0) * rate_per_kg
  static double calculateTotal(double weightGrams, double ratePerKg) {
    return (weightGrams / 1000.0) * ratePerKg;
  }
}