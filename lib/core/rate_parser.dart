// lib/core/rate_parser.dart
// Pure Dart — no Flutter imports. Logic per PRD.md §2.4 and ARCHITECTURE.md §2.2.

import 'dart:math';

/// Parsed rate result from voice transcript
class ParsedRate {
  final String item;          // normalized item name (e.g., "tomato")
  final double ratePerKg;     // ₹ per 1000g
  final double weightGrams;   // if user says "250 gram ka 30 rupaya"
  final bool hasWeight;       // true if weight was in transcript

  const ParsedRate({
    required this.item,
    required this.ratePerKg,
    this.weightGrams = 0,
    this.hasWeight = false,
  });
}

/// Voice rate parser for English, Hinglish, and Devanagari transcripts
class RateParser {
  // Known items glossary (PRD §2.4, ARCHITECTURE §2.2)
  static const Map<String, String> _itemAliases = {
    'tomato': 'tomato', 'tomatoes': 'tomato',
    'potato': 'potato', 'potatoes': 'potato', 'aloo': 'potato',
    'onion': 'onion', 'onions': 'onion', 'pyaz': 'onion', 'pyaaz': 'onion',
    'paneer': 'paneer',
    'apple': 'apple', 'apples': 'apple', 'seb': 'apple',
    'banana': 'banana', 'bananas': 'banana', 'kela': 'banana',
    'sugar': 'sugar', 'chini': 'sugar',
    'dal': 'dal', 'lentil': 'dal', 'lentils': 'dal',
    'rice': 'rice', 'chawal': 'rice',
    'tamatar': 'tomato',
  };

  // Hindi number words → integer (ARCHITECTURE §2.2)
  static const Map<String, int> _hindiNumbers = {
    'ek': 1, 'do': 2, 'teen': 3, 'char': 4, 'chaar': 4, 'paanch': 5, 'panch': 5,
    'chhah': 6, 'chhe': 6, 'saat': 7, 'aath': 8, 'nau': 9, 'das': 10,
    'gyarah': 11, 'barah': 12, 'terah': 13, 'chaudah': 14, 'pandrah': 15,
    'solah': 16, 'satrah': 17, 'atharah': 18, 'unnis': 19, 'bees': 20,
    'tees': 30, 'chalis': 40, 'chaalis': 40, 'pachas': 50, 'saath': 60,
    'sattar': 70, 'assi': 80, 'nabbe': 90, 'sau': 100,
    'hazaar': 1000, 'lakh': 100000,
  };

  // Devanagari digits → ASCII
  static const Map<String, int> _devanagariDigits = {
    '०': 0, '१': 1, '२': 2, '३': 3, '४': 4,
    '५': 5, '६': 6, '७': 7, '८': 8, '९': 9,
  };

  /// Parse a transcript string into structured rate data
  static ParsedRate parse(String transcript) {
    final text = transcript.toLowerCase().trim();

    // 1. Extract Devanagari digits → ASCII
    String asciiText = text;
    _devanagariDigits.forEach((dev, ascii) {
      asciiText = asciiText.replaceAll(dev, ascii.toString());
    });

    // 2. Find rate pattern
    double? ratePerKg;
    double? weightGrams;
    bool hasWeight = false;

    // Pattern: "X rupees per kilo" or "X rupaye kilo" or "X rs kg"
    final ratePerKgRegex = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:rupees?|rupaye?|rs\.?|₹)\s*(?:per|/|for)?\s*(kilo|kg|k)\b',
      caseSensitive: false,
    );
    final m1 = ratePerKgRegex.firstMatch(asciiText);
    if (m1 != null) {
      ratePerKg = double.parse(m1.group(1)!);
    }

    // Pattern: "X rupees for 500g / aadha / pav / paav / 250g / 100g / <N> gram"
    final rateForWeightRegex = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:rupees?|rupaye?|rs\.?|₹)\s*(?:for|per|/)\s*(?:aadha|half|500\s*g|pav|paav|250\s*g|100\s*g|(\d+)\s*gram?)',
      caseSensitive: false,
    );
    final m2 = rateForWeightRegex.firstMatch(asciiText);
    if (m2 != null && ratePerKg == null) {
      final rate = double.parse(m2.group(1)!);
      final weightStr = m2.group(2);
      if (weightStr != null) {
        weightGrams = double.parse(weightStr);
      } else if (asciiText.contains('aadha') || asciiText.contains('half') || asciiText.contains('500')) {
        weightGrams = 500;
      } else if (asciiText.contains('pav') || asciiText.contains('paav') || asciiText.contains('250')) {
        weightGrams = 250;
      } else if (asciiText.contains('100')) {
        weightGrams = 100;
      }
      if (weightGrams != null && weightGrams > 0) {
        ratePerKg = rate * (1000.0 / weightGrams);
        hasWeight = true;
      }
    }

    // Fallback: look for Hindi number words for rate
    if (ratePerKg == null) {
      for (final entry in _hindiNumbers.entries) {
        if (asciiText.contains(entry.key)) {
          // Check if near "rupee" or "rupaye"
          final idx = asciiText.indexOf(entry.key);
          final start = max(0, idx - 10);
          final end = min(asciiText.length, idx + entry.key.length + 10);
          final context = asciiText.substring(start, end);
          if (context.contains('rupee') || context.contains('rupaye') || context.contains('rs') || context.contains('₹')) {
            ratePerKg = entry.value.toDouble();
            break;
          }
        }
      }
    }

    // 3. Extract item name (first unknown word before rate)
    String item = 'unknown';
    final words = asciiText.split(RegExp(r'\s+'));
    for (final w in words) {
      final clean = w.replaceAll(RegExp(r'[^\w]'), '');
      if (_itemAliases.containsKey(clean)) {
        item = _itemAliases[clean]!;
        break;
      }
    }

    // Default if nothing found
    ratePerKg ??= 0.0;

    return ParsedRate(
      item: item,
      ratePerKg: ratePerKg,
      weightGrams: weightGrams ?? 0,
      hasWeight: hasWeight,
    );
  }
}