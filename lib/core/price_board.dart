// Pure Dart helpers for Community "Aaj Ka Bhaav" price board.
// No Flutter imports (PRD §3.1).

const minPriceItemLength = 2;
const maxPriceItemLength = 40;
const maxPriceRatePerKg = 10000.0;

/// Normalizes an item name for grouping, or returns null if invalid.
String? normalizePriceItem(String raw) {
  final collapsed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (collapsed.length < minPriceItemLength ||
      collapsed.length > maxPriceItemLength) {
    return null;
  }
  return collapsed.toLowerCase();
}

/// Returns a user-facing error message if invalid, else null.
String? validatePriceReport(String item, double ratePerKg) {
  if (normalizePriceItem(item) == null) {
    return 'Item name must be $minPriceItemLength to $maxPriceItemLength characters.';
  }
  if (ratePerKg <= 0 || ratePerKg > maxPriceRatePerKg) {
    return 'Rate must be between ₹1 and ₹10,000 per kg.';
  }
  return null;
}

String _fmtRupeeShort(double v) =>
    v == v.roundToDouble() ? '₹${v.round()}' : '₹${v.toStringAsFixed(1)}';

/// Formats a community price range cleanly.
String formatPriceRange(double minRate, double maxRate, double medianRate) {
  if ((maxRate - minRate).abs() < 0.01) {
    return '${_fmtRupeeShort(medianRate)}/kg';
  }
  return '${_fmtRupeeShort(minRate)}–${_fmtRupeeShort(maxRate)}/kg · typical ${_fmtRupeeShort(medianRate)}';
}
