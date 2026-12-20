import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/price_board.dart';

void main() {
  group('normalizePriceItem', () {
    test('trims, collapses whitespace, and lowercases', () {
      expect(normalizePriceItem('  Tomato  '), 'tomato');
      expect(normalizePriceItem('Green   Chilli'), 'green chilli');
    });

    test('rejects empty, 1-char, and >40-char names', () {
      expect(normalizePriceItem(''), isNull);
      expect(normalizePriceItem(' a '), isNull);
      expect(normalizePriceItem('a' * 41), isNull);
      expect(normalizePriceItem('a' * 40), 'a' * 40);
    });
  });

  group('validatePriceReport', () {
    test('validates item and rate bounds', () {
      expect(validatePriceReport('Tomato', 40), isNull);
      expect(validatePriceReport('a', 40), isNotNull);
      expect(validatePriceReport('Tomato', 0), isNotNull);
      expect(validatePriceReport('Tomato', -5), isNotNull);
      expect(validatePriceReport('Tomato', 10001), isNotNull);
    });
  });

  group('formatPriceRange', () {
    test('formats single rate cleanly', () {
      expect(formatPriceRange(40, 40, 40), '₹40/kg');
    });

    test('formats range with typical median', () {
      expect(formatPriceRange(35, 45, 40), '₹35–₹45/kg · typical ₹40');
    });
  });
}
