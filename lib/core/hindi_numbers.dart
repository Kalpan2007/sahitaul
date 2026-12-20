// Number words in Hindi (Latin script and Devanagari) and English.
// Pure Dart: no Flutter imports. PRD §5.2 rules 5 and 6.

/// A number found inside a list of tokens.
class NumberSpan {
  /// Index of the first token of the number.
  final int start;

  /// Index just after the last token of the number.
  final int end;

  final double value;

  /// True when the number was written with digits (e.g. `40`), false when it
  /// was spoken as words (e.g. `tees`, `do sau`).
  final bool fromDigits;

  const NumberSpan(this.start, this.end, this.value, {this.fromDigits = false});

  @override
  String toString() => 'NumberSpan($start..$end = $value)';
}

/// Turns number words into numbers.
///
/// Supports 1–100 in Latin-script Hindi (`tees`), Devanagari (`तीस`) and
/// English (`thirty`, `twenty five`), digits (`30`, `१००`, `1,100`, `1.5`),
/// and hundreds/thousands built from them: `sau`/`सौ`/`hundred` and
/// `hazaar`/`हजार`/`thousand` with a plain multiplier (`do sau` = 200) or
/// `dedh` (×1.5) / `dhai` (×2.5).
class HindiNumbers {
  HindiNumbers._();

  /// Parses a whole phrase as one number. Returns `null` when any word is not
  /// part of a number, e.g. `blah`.
  static double? parse(String text) {
    final tokens = tokenize(text);
    if (tokens.isEmpty) return null;
    final span = readNumberAt(tokens, 0);
    if (span == null || span.end != tokens.length) return null;
    return span.value;
  }

  /// Splits text into lower-case tokens. Devanagari digits become ASCII,
  /// `₹` and `/` become their own tokens, and digits are split from letters
  /// (`40rs` → `40 rs`, `500g` → `500 g`).
  static List<String> tokenize(String text) {
    var s = text.toLowerCase();
    s = s.replaceAllMapped(RegExp('[०-९]'), (m) {
      return (m[0]!.codeUnitAt(0) - 0x0966).toString();
    });
    // Thousands separators inside digits: 1,100 → 1100.
    s = s.replaceAllMapped(RegExp(r'(\d),(\d{3})'), (m) => '${m[1]}${m[2]}');
    s = s.replaceAll('₹', ' ₹ ').replaceAll('/', ' / ').replaceAll('-', ' ');
    // Split digits from letters on either side, but keep decimals together.
    s = s.replaceAllMapped(
      RegExp(r'(\d)([^\d\s.,])'),
      (m) => '${m[1]} ${m[2]}',
    );
    s = s.replaceAllMapped(
      RegExp(r'([^\d\s.,])(\d)'),
      (m) => '${m[1]} ${m[2]}',
    );
    // Remove punctuation that is not part of a number.
    s = s.replaceAll(RegExp(r'''[,!?;:"'()।]'''), ' ');
    s = s.replaceAllMapped(RegExp(r'\.(?!\d)'), (m) => ' ');
    return s
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty && t != '.')
        .toList();
  }

  /// Reads the longest number that starts at [index], or `null`.
  static NumberSpan? readNumberAt(List<String> tokens, int index) {
    if (index >= tokens.length) return null;

    // A thousands group, then an optional below-thousand group.
    final first = _readBelowThousand(tokens, index);
    var i = index;
    double total = 0;
    var fromDigits = false;

    if (first != null) {
      fromDigits = first.fromDigits;
      i = first.end;
      if (i < tokens.length && _isThousand(tokens[i])) {
        total = first.value * 1000;
        i++;
        final rest = _readBelowThousand(tokens, i);
        if (rest != null && rest.value < 1000) {
          total += rest.value;
          i = rest.end;
        }
        return NumberSpan(index, i, total, fromDigits: fromDigits);
      }
      if (first.isFractionOnly) return null;
      return NumberSpan(index, i, first.value, fromDigits: fromDigits);
    }

    if (_isThousand(tokens[index])) {
      total = 1000;
      i = index + 1;
      final rest = _readBelowThousand(tokens, i);
      if (rest != null && !rest.isFractionOnly && rest.value < 1000) {
        total += rest.value;
        i = rest.end;
      }
      return NumberSpan(index, i, total);
    }
    return null;
  }

  /// Finds every number in [tokens], left to right, without overlaps.
  static List<NumberSpan> findAll(List<String> tokens) {
    final spans = <NumberSpan>[];
    var i = 0;
    while (i < tokens.length) {
      final span = readNumberAt(tokens, i);
      if (span != null) {
        spans.add(span);
        i = span.end;
      } else {
        i++;
      }
    }
    return spans;
  }

  /// Value of a single word from 1 to 100 (`tees`, `तीस`, `thirty`), or null.
  static int? wordValue(String word) {
    if (_isHundred(word)) return 100;
    return _words[_normalize(word)];
  }

  // ---------------------------------------------------------------------------

  static _Group? _readBelowThousand(List<String> tokens, int index) {
    if (index >= tokens.length) return null;
    final t = tokens[index];

    double? multiplier;
    var fractionOnly = false;
    var fromDigits = false;
    var i = index;

    final digits = double.tryParse(t);
    if (digits != null && RegExp(r'^\d+(\.\d+)?$').hasMatch(t)) {
      multiplier = digits;
      fromDigits = true;
      i++;
    } else if (_fractions.containsKey(_normalize(t))) {
      multiplier = _fractions[_normalize(t)];
      fractionOnly = true;
      i++;
    } else {
      final below = _readBelowHundredWords(tokens, index);
      if (below != null) {
        multiplier = below.value;
        i = below.end;
      }
    }

    if (i < tokens.length && _isHundred(tokens[i])) {
      final base = (multiplier ?? 1) * 100;
      if (multiplier != null && multiplier >= 100) {
        // "200 sau" is not a number phrase we support.
        return _Group(index, i, multiplier, fromDigits: fromDigits);
      }
      var end = i + 1;
      var value = base;
      // "two hundred and ten"
      if (end < tokens.length &&
          tokens[end] == 'and' &&
          _readBelowHundred(tokens, end + 1) != null) {
        end++;
      }
      final rest = _readBelowHundred(tokens, end);
      if (rest != null) {
        value += rest.value;
        end = rest.end;
      }
      return _Group(index, end, value, fromDigits: fromDigits);
    }

    if (multiplier == null) return null;
    return _Group(
      index,
      i,
      multiplier,
      fromDigits: fromDigits,
      fractionOnly: fractionOnly,
    );
  }

  /// 1–99 as digits or words (used after `sau`/`hundred`).
  static _Group? _readBelowHundred(List<String> tokens, int index) {
    if (index >= tokens.length) return null;
    final t = tokens[index];
    if (RegExp(r'^\d+$').hasMatch(t)) {
      final v = double.parse(t);
      if (v >= 1 && v < 100) return _Group(index, index + 1, v);
      return null;
    }
    final words = _readBelowHundredWords(tokens, index);
    if (words != null && words.value < 100) return words;
    return null;
  }

  /// 1–100 as words, including English compounds like `twenty five`.
  static _Group? _readBelowHundredWords(List<String> tokens, int index) {
    if (index >= tokens.length) return null;
    final t = tokens[index];
    if (_isHundred(t)) return null;
    final v = _words[_normalize(t)];
    if (v == null) return null;
    final tens = _englishTens[t];
    if (tens != null && index + 1 < tokens.length) {
      final unit = _englishUnits[tokens[index + 1]];
      if (unit != null && unit < 10) {
        return _Group(index, index + 2, (tens + unit).toDouble());
      }
    }
    return _Group(index, index + 1, v.toDouble());
  }

  static bool _isHundred(String t) => _hundredWords.contains(_normalize(t));
  static bool _isThousand(String t) => _thousandWords.contains(_normalize(t));

  /// Folds common spelling differences so `chaalees` and `chalis` match.
  /// Devanagari: drops the nukta and treats chandrabindu as anusvara.
  static String _normalize(String word) {
    var w = word.toLowerCase();
    if (RegExp('[ऀ-ॿ]').hasMatch(w)) {
      return w.replaceAll('़', '').replaceAll('ँ', 'ं');
    }
    w = w
        .replaceAll('aa', 'a')
        .replaceAll('ee', 'i')
        .replaceAll('ii', 'i')
        .replaceAll('oo', 'u')
        .replaceAll('chh', 'ch')
        .replaceAll('w', 'v');
    return w;
  }

  static final Map<String, int> _words = _buildWords();

  static Map<String, int> _buildWords() {
    final map = <String, int>{};
    void add(int value, List<String> spellings) {
      for (final s in spellings) {
        final key = _normalize(s);
        final existing = map[key];
        if (existing != null && existing != value) {
          throw StateError('Number word "$s" means both $existing and $value');
        }
        map[key] = value;
      }
    }

    for (final entry in hindiLatin.entries) {
      add(entry.key, entry.value);
    }
    for (final entry in hindiDevanagari.entries) {
      add(entry.key, entry.value);
    }
    _englishUnits.forEach((w, v) => add(v, [w]));
    _englishTens.forEach((w, v) => add(v, [w]));
    return map;
  }

  static const Set<String> _hundredWords = {'sau', 'सौ', 'hundred'};
  static const Set<String> _thousandWords = {
    'hazar',
    'hajar',
    'hazaar',
    'hajaar',
    'हजार',
    'thousand',
  };

  static final Map<String, double> _fractions = {
    _normalize('dedh'): 1.5,
    _normalize('derh'): 1.5,
    _normalize('dhai'): 2.5,
    _normalize('dhaai'): 2.5,
    _normalize('adhai'): 2.5,
    _normalize('arhai'): 2.5,
    _normalize('डेढ़'): 1.5,
    _normalize('ढाई'): 2.5,
    _normalize('अढ़ाई'): 2.5,
  };

  static const Map<String, int> _englishUnits = {
    'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, //
    'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11,
    'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
    'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
  };

  static const Map<String, int> _englishTens = {
    'twenty': 20, 'thirty': 30, 'forty': 40, 'fourty': 40, 'fifty': 50, //
    'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
  };

  /// 1–100 in Latin-script Hindi, with the spellings speech engines produce.
  static const Map<int, List<String>> hindiLatin = {
    1: ['ek'],
    2: ['do', 'doh'],
    3: ['teen', 'tin'],
    4: ['char', 'chaar'],
    5: ['paanch', 'panch', 'paach'],
    6: ['chhah', 'chhe', 'chheh', 'chhai', 'chhey'],
    7: ['saat', 'sat'],
    8: ['aath', 'ath'],
    9: ['nau', 'nao'],
    10: ['das', 'dus'],
    11: ['gyarah', 'gyaarah', 'gyara', 'igyarah'],
    12: ['barah', 'baarah', 'bara'],
    13: ['terah', 'tera'],
    14: ['chaudah', 'chauda', 'chodah'],
    15: ['pandrah', 'pandra', 'pandarah'],
    16: ['solah', 'sola'],
    17: ['satrah', 'satra', 'satarah'],
    18: ['atharah', 'athara', 'attharah', 'athaarah'],
    19: ['unnis', 'unees', 'unnees', 'unis'],
    20: ['bees', 'bis'],
    21: ['ikkis', 'ikkees'],
    22: ['bais', 'baees', 'baais'],
    23: ['teis', 'teyis', 'teyees', 'taees'],
    24: ['chaubis', 'chaubees', 'chobis'],
    25: ['pachchis', 'pachees', 'pachis', 'pacchis', 'pachchees'],
    26: ['chhabbis', 'chhabbees'],
    27: ['sattais', 'sattaees', 'sattaais'],
    28: ['athais', 'atthais', 'atthaees', 'athaees', 'athaais'],
    29: ['untis', 'untees', 'unatis'],
    30: ['tees', 'tis'],
    31: ['ikattis', 'iktees', 'ikatis', 'iktis', 'ikattees'],
    32: ['battis', 'battees'],
    33: ['taintis', 'taintees', 'tentis', 'tetis'],
    34: ['chautis', 'chauntees', 'chauntis', 'chotis'],
    35: ['paintis', 'paintees', 'pentis'],
    36: ['chhattis', 'chhattees'],
    37: ['saintis', 'saintees', 'sentis'],
    38: ['adtis', 'artis', 'adtees', 'artees', 'adatis'],
    39: ['untalis', 'untalees', 'unchalis'],
    40: ['chalis', 'chaalis', 'chaalees', 'chalees'],
    41: ['iktalis', 'iktalees', 'ikatalis'],
    42: ['bayalis', 'bayalees', 'byalis'],
    43: ['taintalis', 'taintalees', 'tentalis'],
    44: ['chavalis', 'chauvalis', 'chauvalees', 'chavalees', 'chawalis'],
    45: ['paintalis', 'paintalees', 'pentalis'],
    46: ['chhiyalis', 'chhiyalees'],
    47: ['saintalis', 'saintalees', 'sentalis'],
    48: ['adtalis', 'artalis', 'adtalees', 'artalees'],
    49: ['unchas', 'unchaas'],
    50: ['pachas', 'pachaas'],
    51: ['ikyavan', 'ikyaavan', 'ekyavan'],
    52: ['bavan', 'baavan'],
    53: ['tirpan', 'tirepan', 'trepan'],
    54: ['chauvan', 'chovan'],
    55: ['pachpan'],
    56: ['chhappan'],
    57: ['sattavan', 'sattaavan'],
    58: ['atthavan', 'athavan', 'athaavan', 'atthaavan'],
    59: ['unsath', 'unsaath'],
    60: ['saath', 'sath'],
    61: ['iksath', 'iksaath', 'ekasath'],
    62: ['basath', 'baasath'],
    63: ['tirsath', 'tiresath', 'tresath'],
    64: ['chausath', 'chaunsath', 'chosath'],
    65: ['painsath', 'pensath'],
    66: ['chhiyasath', 'chhiyaasath'],
    67: ['sadsath', 'sarsath'],
    68: ['adsath', 'arsath', 'adasath'],
    69: ['unhattar'],
    70: ['sattar'],
    71: ['ikhattar', 'ikahattar'],
    72: ['bahattar'],
    73: ['tihattar'],
    74: ['chauhattar'],
    75: ['pachhattar', 'pachattar'],
    76: ['chhihattar'],
    77: ['satattar', 'sathattar', 'satahattar'],
    78: ['athattar', 'athhattar', 'athahattar'],
    79: ['unasi', 'unaasi', 'unyasi', 'unnasi'],
    80: ['assi', 'asi'],
    81: ['ikyasi', 'ikyaasi'],
    82: ['bayasi', 'bayaasi', 'byasi'],
    83: ['tirasi', 'tiraasi'],
    84: ['chaurasi', 'chauraasi'],
    85: ['pachasi', 'pachaasi'],
    86: ['chhiyasi', 'chhiyaasi'],
    87: ['sattasi', 'sattaasi'],
    88: ['athasi', 'athaasi', 'atthasi'],
    89: ['navasi', 'nawasi', 'navaasi'],
    90: ['nabbe', 'nabe'],
    91: ['ikyanve', 'ikyaanave', 'ikyanave', 'ikyanbe'],
    92: ['banve', 'baanave', 'banave', 'baanbe'],
    93: ['tiranve', 'tiraanave', 'tiranave', 'tiranbe'],
    94: ['chauranve', 'chauraanave', 'chauranave', 'chauranbe'],
    95: ['pachanve', 'pachaanave', 'panchanve', 'pachanbe'],
    96: ['chhiyanve', 'chhiyaanave', 'chhiyanave', 'chhiyanbe'],
    97: ['sattanve', 'sattaanave', 'sattanave', 'sattanbe'],
    98: ['atthanve', 'atthaanave', 'atthanave', 'athanve', 'atthanbe'],
    99: ['ninyanve', 'ninyaanave', 'ninyanave', 'ninyanbe'],
  };

  /// 1–100 in Devanagari, with common alternative spellings.
  static const Map<int, List<String>> hindiDevanagari = {
    1: ['एक'],
    2: ['दो'],
    3: ['तीन'],
    4: ['चार'],
    5: ['पांच', 'पाँच'],
    6: ['छह', 'छः', 'छे'],
    7: ['सात'],
    8: ['आठ'],
    9: ['नौ'],
    10: ['दस'],
    11: ['ग्यारह'],
    12: ['बारह'],
    13: ['तेरह'],
    14: ['चौदह'],
    15: ['पंद्रह', 'पन्द्रह'],
    16: ['सोलह'],
    17: ['सत्रह'],
    18: ['अठारह'],
    19: ['उन्नीस'],
    20: ['बीस'],
    21: ['इक्कीस'],
    22: ['बाईस'],
    23: ['तेईस'],
    24: ['चौबीस'],
    25: ['पच्चीस'],
    26: ['छब्बीस'],
    27: ['सत्ताईस'],
    28: ['अट्ठाईस', 'अठाईस'],
    29: ['उनतीस', 'उन्तीस'],
    30: ['तीस'],
    31: ['इकतीस', 'इकत्तीस'],
    32: ['बत्तीस'],
    33: ['तैंतीस', 'तेंतीस'],
    34: ['चौंतीस', 'चौतीस'],
    35: ['पैंतीस'],
    36: ['छत्तीस'],
    37: ['सैंतीस'],
    38: ['अड़तीस'],
    39: ['उनतालीस', 'उन्तालीस'],
    40: ['चालीस'],
    41: ['इकतालीस'],
    42: ['बयालीस'],
    43: ['तैंतालीस'],
    44: ['चौवालीस', 'चवालीस'],
    45: ['पैंतालीस'],
    46: ['छियालीस'],
    47: ['सैंतालीस'],
    48: ['अड़तालीस'],
    49: ['उनचास'],
    50: ['पचास'],
    51: ['इक्यावन'],
    52: ['बावन'],
    53: ['तिरपन', 'तिरेपन'],
    54: ['चौवन'],
    55: ['पचपन'],
    56: ['छप्पन'],
    57: ['सत्तावन'],
    58: ['अट्ठावन', 'अठावन'],
    59: ['उनसठ'],
    60: ['साठ'],
    61: ['इकसठ'],
    62: ['बासठ'],
    63: ['तिरसठ', 'तिरेसठ'],
    64: ['चौंसठ', 'चौसठ'],
    65: ['पैंसठ'],
    66: ['छियासठ'],
    67: ['सड़सठ', 'सरसठ'],
    68: ['अड़सठ'],
    69: ['उनहत्तर'],
    70: ['सत्तर'],
    71: ['इकहत्तर'],
    72: ['बहत्तर'],
    73: ['तिहत्तर'],
    74: ['चौहत्तर'],
    75: ['पचहत्तर'],
    76: ['छिहत्तर'],
    77: ['सतहत्तर'],
    78: ['अठहत्तर'],
    79: ['उन्यासी', 'उनासी'],
    80: ['अस्सी'],
    81: ['इक्यासी'],
    82: ['बयासी'],
    83: ['तिरासी'],
    84: ['चौरासी'],
    85: ['पचासी'],
    86: ['छियासी'],
    87: ['सत्तासी'],
    88: ['अठासी'],
    89: ['नवासी'],
    90: ['नब्बे'],
    91: ['इक्यानबे', 'इक्यानवे'],
    92: ['बानबे', 'बानवे'],
    93: ['तिरानबे', 'तिरानवे'],
    94: ['चौरानबे', 'चौरानवे'],
    95: ['पचानबे', 'पंचानबे', 'पचानवे', 'पंचानवे'],
    96: ['छियानबे', 'छियानवे'],
    97: ['सत्तानबे', 'सत्तानवे'],
    98: ['अट्ठानबे', 'अट्ठानवे'],
    99: ['निन्यानबे', 'निन्यानवे'],
  };
}

class _Group {
  final int start;
  final int end;
  final double value;
  final bool fromDigits;
  final bool fractionOnly;

  const _Group(
    this.start,
    this.end,
    this.value, {
    this.fromDigits = false,
    this.fractionOnly = false,
  });

  bool get isFractionOnly => fractionOnly;
}
