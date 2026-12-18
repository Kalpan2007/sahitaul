// Rate parser and spoken-reading parser. Pure Dart: no Flutter imports.
// PRD §5.2 (rate phrases) and §7 (spoken readings in the scale check).

import 'hindi_numbers.dart';

enum RateParseError {
  emptyInput('EMPTY_INPUT'),
  noPriceFound('NO_PRICE_FOUND');

  const RateParseError(this.code);
  final String code;

  String get message => switch (this) {
    RateParseError.emptyInput => 'Nothing was heard. Please try again.',
    RateParseError.noPriceFound =>
      "Couldn't find a price. Say it like "
          '"Tomato 40 rupees kilo".',
  };
}

class RateParseResult {
  /// What was bought, e.g. `tomato`. Null when no words came before the price.
  final String? item;

  /// Price for 1,000 g.
  final double? ratePerKg;

  /// True when no unit word was heard and 1 kg was assumed. The UI asks
  /// "Per kg?".
  final bool unitAssumed;

  final RateParseError? error;

  /// The rupee amount that was heard, and the grams it was for.
  final double? price;
  final double? unitGrams;

  const RateParseResult._({
    this.item,
    this.ratePerKg,
    this.unitAssumed = false,
    this.error,
    this.price,
    this.unitGrams,
  });

  const RateParseResult._error(RateParseError e) : this._(error: e);

  bool get isValid => error == null;
}

class RateParser {
  RateParser._();

  static const _currency = {
    '₹', 'rs', 'rupees', 'rupee', 'rupaye', 'rupaya', 'rupay', 'rupye', //
    'rupiya', 'rupiye', 'rupe', 'रुपये', 'रुपया', 'रुपए', 'रुपय', 'रु',
  };

  /// Currency marks written before the number (`₹40`, `rs 40`).
  static const _prefixCurrency = {'₹', 'rs', 'रु'};

  static const _gramWords = {'gram', 'grams', 'g', 'gm', 'gms', 'gr', 'ग्राम'};
  static const _kiloWords = {
    'kilo', 'kilos', 'kg', 'kgs', 'kilogram', 'kilograms', 'किलो', //
    'किलोग्राम',
  };
  static const _halfWords = {'aadha', 'adha', 'aadhaa', 'आधा', 'half'};
  static const _quarterWords = {'pav', 'paav', 'pao', 'pau', 'पाव'};

  /// Words dropped from the end of the item, e.g. "tamatar ka bhav".
  static const _itemFillers = {
    'ka', 'ke', 'ki', 'का', 'के', 'की', 'rate', 'bhav', 'bhaav', 'भाव', //
    'daam', 'दाम', 'is', 'at', 'for', 'per', 'the', 'price', '/',
  };

  /// Parses a rate phrase such as "Aloo tees rupaye kilo".
  static RateParseResult parse(String text) {
    final tokens = HindiNumbers.tokenize(text);
    if (tokens.isEmpty) {
      return const RateParseResult._error(RateParseError.emptyInput);
    }

    final numbers = HindiNumbers.findAll(tokens);
    final units = _findUnits(tokens, numbers);
    final unitNumberStarts = {
      for (final u in units)
        if (u.numberSpan != null) u.numberSpan!.start,
    };
    final candidates = numbers
        .where((n) => !unitNumberStarts.contains(n.start))
        .toList();

    final price = _findPrice(tokens, candidates);
    if (price == null) {
      return const RateParseResult._error(RateParseError.noPriceFound);
    }

    _Unit? unit;
    var best = 1 << 30;
    for (final u in units) {
      final distance = u.start >= price.end
          ? u.start - price.end
          : price.start - u.end;
      if (distance < best) {
        best = distance;
        unit = u;
      }
    }
    final unitGrams = unit?.grams ?? 1000;

    return RateParseResult._(
      item: _item(tokens, numbers, units),
      ratePerKg: price.value * 1000 / unitGrams,
      unitAssumed: unit == null,
      price: price.value,
      unitGrams: unitGrams,
    );
  }

  static List<_Unit> _findUnits(List<String> tokens, List<NumberSpan> numbers) {
    final units = <_Unit>[];
    final used = <int>{};
    for (final n in numbers) {
      if (n.end < tokens.length && _gramWords.contains(tokens[n.end])) {
        units.add(_Unit(n.start, n.end + 1, n.value, n));
        used.addAll([for (var i = n.start; i <= n.end; i++) i]);
      }
    }
    for (var i = 0; i < tokens.length; i++) {
      if (used.contains(i)) continue;
      final t = tokens[i];
      final nextIsKilo =
          i + 1 < tokens.length && _kiloWords.contains(tokens[i + 1]);
      if (_halfWords.contains(t)) {
        units.add(_Unit(i, nextIsKilo ? i + 2 : i + 1, 500));
        if (nextIsKilo) used.add(i + 1);
      } else if (_quarterWords.contains(t)) {
        units.add(_Unit(i, nextIsKilo ? i + 2 : i + 1, 250));
        if (nextIsKilo) used.add(i + 1);
      } else if (_kiloWords.contains(t)) {
        units.add(_Unit(i, i + 1, 1000));
      }
    }
    units.sort((a, b) => a.start.compareTo(b.start));
    return units;
  }

  static NumberSpan? _findPrice(List<String> tokens, List<NumberSpan> nums) {
    NumberSpan? endingAt(int i) {
      for (final n in nums) {
        if (n.end == i) return n;
      }
      return null;
    }

    NumberSpan? startingAt(int i) {
      for (final n in nums) {
        if (n.start == i) return n;
      }
      return null;
    }

    for (var i = 0; i < tokens.length; i++) {
      if (!_currency.contains(tokens[i])) continue;
      final before = endingAt(i);
      final after = startingAt(i + 1);
      final found = _prefixCurrency.contains(tokens[i])
          ? (after ?? before)
          : (before ?? after);
      if (found != null) return found;
    }
    return nums.isEmpty ? null : nums.last;
  }

  static String? _item(
    List<String> tokens,
    List<NumberSpan> numbers,
    List<_Unit> units,
  ) {
    var stop = tokens.length;
    if (numbers.isNotEmpty) stop = numbers.first.start;
    if (units.isNotEmpty && units.first.start < stop) stop = units.first.start;
    final words = tokens
        .sublist(0, stop)
        .where((t) => !_currency.contains(t))
        .toList();
    while (words.isNotEmpty && _itemFillers.contains(words.last)) {
      words.removeLast();
    }
    return words.isEmpty ? null : words.join(' ');
  }
}

class _Unit {
  final int start;
  final int end;
  final double grams;
  final NumberSpan? numberSpan;
  const _Unit(this.start, this.end, this.grams, [this.numberSpan]);
}

/// Parses a spoken scale reading into grams, e.g. "two thirty" → 230,
/// "do sau tees" → 230, "1.1 kilo" → 1100. Returns null if no number was heard.
double? parseSpokenReading(String text) {
  final tokens = HindiNumbers.tokenize(text);
  if (tokens.isEmpty) return null;
  final hasKilo = tokens.any(RateParser._kiloWords.contains);
  final hasGram = tokens.any(RateParser._gramWords.contains);

  final spans = HindiNumbers.findAll(tokens);
  if (spans.isEmpty) {
    if (hasKilo) {
      if (tokens.any(RateParser._halfWords.contains)) return 500;
      if (tokens.any(RateParser._quarterWords.contains)) return 250;
      for (final t in tokens) {
        if (t == 'dedh' || t == 'डेढ़' || t == 'डेढ') return 1500;
        if (t == 'dhai' || t == 'ढाई') return 2500;
      }
    }
    return null;
  }

  var value = spans.first.value;
  // "two thirty" → 230, "twelve fifty" → 1250.
  if (spans.length >= 2 &&
      spans[0].end == spans[1].start &&
      _isWholeBelow100(spans[0].value) &&
      _isWholeBelow100(spans[1].value) &&
      spans[1].value >= 10) {
    value = spans[0].value * 100 + spans[1].value;
  }
  if (hasKilo && !hasGram && value < 100) value *= 1000;
  return value;
}

bool _isWholeBelow100(double v) => v >= 1 && v < 100 && v == v.roundToDouble();
