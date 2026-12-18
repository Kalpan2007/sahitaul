// lib/core/rate_parser.dart
// Pure Dart — no Flutter imports. Logic per PRD.md §2.4 and ARCHITECTURE.md §2.2.

import 'dart:math';

/// Parsed rate & weight result from voice dictation
class ParsedRate {
  final String item;        // normalized item name (e.g., "tomato")
  final double ratePerKg;   // ₹ per 1000g
  final double weightGrams; // extracted weight in grams (e.g., 500.0)
  final bool hasWeight;     // true if weight was in transcript

  const ParsedRate({
    required this.item,
    required this.ratePerKg,
    this.weightGrams = 0,
    this.hasWeight = false,
  });
}

/// Voice rate & weight autofill parser for English, Hinglish, and Devanagari transcripts
class RateParser {
  // Known items glossary (PRD §2.4, ARCHITECTURE §2.2 + Indian market items)
  static const Map<String, String> _itemAliases = {
    'tomato': 'tomato', 'tomatoes': 'tomato', 'tamatar': 'tomato', 'टमाटर': 'tomato',
    'potato': 'potato', 'potatoes': 'potato', 'aloo': 'potato', 'alu': 'potato', 'आलू': 'potato',
    'onion': 'onion', 'onions': 'onion', 'pyaz': 'onion', 'pyaaz': 'onion', 'प्याज': 'onion', 'प्याज़': 'onion',
    'paneer': 'paneer', 'पनीर': 'paneer',
    'apple': 'apple', 'apples': 'apple', 'seb': 'apple', 'सेब': 'apple',
    'banana': 'banana', 'bananas': 'banana', 'kela': 'banana', 'केला': 'banana',
    'sugar': 'sugar', 'chini': 'sugar', 'चीनी': 'sugar',
    'dal': 'dal', 'lentil': 'dal', 'lentils': 'dal', 'दाल': 'dal',
    'rice': 'rice', 'chawal': 'rice', 'चावल': 'rice',
    'bhindi': 'bhindi', 'okra': 'bhindi', 'ladyfinger': 'bhindi',
    'gobhi': 'gobhi', 'gobi': 'gobhi', 'cauliflower': 'gobhi',
    'matar': 'matar', 'peas': 'matar',
    'gajar': 'gajar', 'carrot': 'gajar', 'carrots': 'gajar',
    'mirch': 'mirch', 'chilli': 'mirch', 'chili': 'mirch',
    'nimbu': 'nimbu', 'lemon': 'nimbu',
    'adrak': 'adrak', 'ginger': 'adrak',
    'lahsun': 'lahsun', 'garlic': 'lahsun',
    'palak': 'palak', 'spinach': 'palak',
    'mango': 'mango', 'mangoes': 'mango', 'aam': 'mango',
    'grapes': 'grapes', 'angoor': 'grapes',
    'atta': 'atta', 'flour': 'atta',
    'oil': 'oil', 'tel': 'oil',
    'milk': 'milk', 'doodh': 'milk',
    'chicken': 'chicken', 'mutton': 'mutton', 'fish': 'fish',
    'mithai': 'mithai', 'sweets': 'mithai',
  };

  // Hindi number words -> integer (ARCHITECTURE §2.2)
  static const Map<String, int> _hindiNumbers = {
    'ek': 1, 'do': 2, 'teen': 3, 'char': 4, 'chaar': 4, 'paanch': 5, 'panch': 5,
    'chhah': 6, 'chhe': 6, 'saat': 7, 'aath': 8, 'nau': 9, 'das': 10,
    'gyarah': 11, 'barah': 12, 'terah': 13, 'chaudah': 14, 'pandrah': 15,
    'solah': 16, 'satrah': 17, 'atharah': 18, 'unnis': 19, 'bees': 20,
    'tees': 30, 'chalis': 40, 'chaalis': 40, 'pachas': 50, 'saath': 60,
    'sattar': 70, 'assi': 80, 'nabbe': 90, 'sau': 100,
    'hazaar': 1000, 'lakh': 100000,
  };

  // Devanagari digits -> ASCII
  static const Map<String, int> _devanagariDigits = {
    '०': 0, '१': 1, '२': 2, '३': 3, '४': 4,
    '५': 5, '६': 6, '७': 7, '८': 8, '९': 9,
  };

  /// Normalize Devanagari digits and dictation synonyms before parsing
  static String _normalizeTranscript(String transcript) {
    var s = transcript.toLowerCase().trim();
    _devanagariDigits.forEach((dev, ascii) {
      s = s.replaceAll(dev, ascii.toString());
    });
    // Normalize common dictation unit variants
    s = s
        .replaceAll(RegExp(r'\bkilograms?\b'), 'kg')
        .replaceAll(RegExp(r'\bkilos\b'), 'kilo')
        .replaceAll(RegExp(r'\bkgs\b'), 'kg')
        .replaceAll(RegExp(r'\bgrams?\b'), 'gram')
        .replaceAll(RegExp(r'\bgms?\b'), 'gram')
        .replaceAll('किलोग्राम', 'किलो');
    return s;
  }

  /// Parse a transcript string into structured item, rate, and weight data
  static ParsedRate parse(String transcript) {
    final asciiText = _normalizeTranscript(transcript);

    double? ratePerKg;
    double? weightGrams;
    bool hasWeight = false;

    // 1. Pattern: "₹40/kg" or "40 rupees per kilo" or "४० रुपये किलो"
    final ratePerKgRegex = RegExp(
      r'(?:₹|rs\.?)?\s*(\d+(?:\.\d+)?)\s*(?:rupees?|rupaye?|rupaya|rupay|rs\.?|₹|रुपये|रुपए|रुपया)?\s*(?:per|/|for|का|ka)?\s*(kilo|kg|k|किलो)(?=\s|$|[.,!?])|(?:₹|rs\.?)\s*(\d+(?:\.\d+)?)\s*(?:per|/)?\s*(kilo|kg|k|किलो)(?=\s|$|[.,!?])',
      caseSensitive: false,
      unicode: true,
    );
    final m1 = ratePerKgRegex.firstMatch(asciiText);
    if (m1 != null) {
      final numStr = m1.group(1) ?? m1.group(3);
      if (numStr != null) {
        ratePerKg = double.parse(numStr);
      }
    }

    // 2. Pattern: "X rupees for 500g / aadha / pav / paav / 250g / 100g / <N> gram"
    final rateForWeightRegex = RegExp(
      r'(?:₹|rs\.?)?\s*(\d+(?:\.\d+)?)\s*(?:rupees?|rupaye?|rupaya|rupay|rs\.?|₹|रुपये|रुपए|रुपया)\s*(?:for|per|/|in)?\s*(?:(aadha|half|आधा)\s*(?:kilo|kg|किलो)?|(pav|paav|pao|पाव)|(\d+(?:\.\d+)?)\s*(?:gram|g|ग्राम)(?=\s|$|[.,!?]))',
      caseSensitive: false,
      unicode: true,
    );
    final m2 = rateForWeightRegex.firstMatch(asciiText);
    if (m2 != null && ratePerKg == null) {
      final rate = double.parse(m2.group(1)!);
      if (m2.group(2) != null) {
        weightGrams = 500;
      } else if (m2.group(3) != null) {
        weightGrams = 250;
      } else if (m2.group(4) != null) {
        weightGrams = double.parse(m2.group(4)!);
      }
      if (weightGrams != null && weightGrams > 0) {
        ratePerKg = rate * (1000.0 / weightGrams);
        hasWeight = true;
      }
    }

    // 2b. Pattern: "<N> gram ka <rate> rupaya"
    if (ratePerKg == null) {
      final weightFirstRegex = RegExp(
        r'(\d+(?:\.\d+)?)\s*(?:gram|g|ग्राम)\s*(?:ka|ke|ki|for|का)?\s*(?:₹|rs\.?)?\s*(\d+(?:\.\d+)?)\s*(?:rupees?|rupaye?|rupaya|rupay|rs\.?|₹|रुपये|रुपए|रुपया)?',
        caseSensitive: false,
        unicode: true,
      );
      final m2b = weightFirstRegex.firstMatch(asciiText);
      if (m2b != null) {
        weightGrams = double.parse(m2b.group(1)!);
        final rate = double.parse(m2b.group(2)!);
        if (weightGrams > 0) {
          ratePerKg = rate * (1000.0 / weightGrams);
          hasWeight = true;
        }
      }
    }

    // 3. Extract standalone weight if not already captured (e.g. "500 gram tamatar 40 rs kilo" or "1.5 kg")
    if (!hasWeight) {
      final gramWeightMatch = RegExp(
        r'(\d+(?:\.\d+)?)\s*(?:gram|g|ग्राम)(?=\s|$|[.,!?])',
        caseSensitive: false,
        unicode: true,
      ).firstMatch(asciiText);
      if (gramWeightMatch != null) {
        weightGrams = double.parse(gramWeightMatch.group(1)!);
        hasWeight = weightGrams > 0;
      } else {
        // Check "<N> kg/kilo" ONLY when not preceded by currency (rupees/rs/₹)
        final kgWeightMatch = RegExp(
          r'(?<!₹\s*)(?<!rs\.?\s*)(\d+(?:\.\d+)?)\s*(?:kg|kilo|किलो)(?=\s|$|[.,!?])',
          caseSensitive: false,
          unicode: true,
        ).firstMatch(asciiText);
        if (kgWeightMatch != null) {
          // Make sure this match isn't the same token as ratePerKg
          final candidate = double.parse(kgWeightMatch.group(1)!);
          final beforeMatch = asciiText.substring(0, kgWeightMatch.start);
          final isCurrencyBefore = RegExp(
            r'(?:rupees?|rupaye?|rupaya|rs\.?|₹|रुपये)\s*$',
            caseSensitive: false,
            unicode: true,
          ).hasMatch(beforeMatch);
          if (!isCurrencyBefore && candidate > 0 && candidate <= 20) {
            // Heuristic: if ratePerKg already found or phrase has no currency for this number, treat <=20 kg as weight
            if (ratePerKg != null || !asciiText.contains('rupee') && !asciiText.contains('rupay') && !asciiText.contains('rs') && !asciiText.contains('₹')) {
              weightGrams = candidate * 1000.0;
              hasWeight = true;
            }
          }
        } else if (RegExp(r'\b(aadha|half)\s*(kilo|kg)?\b').hasMatch(asciiText)) {
          weightGrams = 500;
          hasWeight = true;
        } else if (RegExp(r'\b(pav|paav|pao)\b').hasMatch(asciiText)) {
          weightGrams = 250;
          hasWeight = true;
        } else if (RegExp(r'\bdedh\b').hasMatch(asciiText)) {
          weightGrams = 1500;
          hasWeight = true;
        } else if (RegExp(r'\bdhai\b').hasMatch(asciiText)) {
          weightGrams = 2500;
          hasWeight = true;
        }
      }
    }

    // 4. Fallback: look for Hindi number words for rate
    if (ratePerKg == null) {
      final sortedEntries = _hindiNumbers.entries.toList()
        ..sort((a, b) => b.key.length.compareTo(a.key.length));
      for (final entry in sortedEntries) {
        final wordMatch =
            RegExp(r'\b' + RegExp.escape(entry.key) + r'\b').firstMatch(asciiText);
        if (wordMatch != null) {
          final idx = wordMatch.start;
          final start = max(0, idx - 12);
          final end = min(asciiText.length, idx + entry.key.length + 12);
          final context = asciiText.substring(start, end);
          if (context.contains('rupee') ||
              context.contains('rupay') ||
              context.contains('rs') ||
              context.contains('₹') ||
              context.contains('kilo') ||
              context.contains('kg')) {
            ratePerKg = entry.value.toDouble();
            break;
          }
        }
      }
    }

    // 4b. Fallback: "<number> rupees/rs/₹" without unit -> assume per kg
    if (ratePerKg == null) {
      final currencyOnlyMatch = RegExp(
        r'(?:₹|rs\.?)\s*(\d+(?:\.\d+)?)|(\d+(?:\.\d+)?)\s*(?:rupees?|rupaye?|rupaya|rupay|rs\.?|₹|रुपये|रुपए|रुपया)',
        caseSensitive: false,
        unicode: true,
      ).firstMatch(asciiText);
      if (currencyOnlyMatch != null) {
        final numStr = currencyOnlyMatch.group(1) ?? currencyOnlyMatch.group(2);
        if (numStr != null) {
          ratePerKg = double.parse(numStr);
        }
      }
    }

    // 5. Extract item name (preserving Unicode/Devanagari characters)
    String item = 'unknown';
    final words = asciiText.split(RegExp(r'\s+'));
    for (final w in words) {
      final clean = w.replaceAll(RegExp(r'''[.,!?;:"'()₹/]'''), '');
      if (_itemAliases.containsKey(clean)) {
        item = _itemAliases[clean]!;
        break;
      }
    }

    ratePerKg ??= 0.0;

    return ParsedRate(
      item: item,
      ratePerKg: ratePerKg,
      weightGrams: weightGrams ?? 0,
      hasWeight: hasWeight,
    );
  }
}
