// Helpers for reading the JSON fixtures in test/fixtures/.
// Key names are looked up from a short list of spellings, because the
// fixture files were written by a separate reference script.
import 'package:flutter_test/flutter_test.dart';

/// The list of cases: either the top-level list or its `cases` field.
List<Map<String, dynamic>> fixtureCases(Object? json) {
  final list = json is Map ? (json['cases'] ?? json.values.first) : json;
  return (list as List).map((e) => asMap(e)).toList();
}

Map<String, dynamic> asMap(Object? v) =>
    v == null ? <String, dynamic>{} : Map<String, dynamic>.from(v as Map);

/// First key in [keys] that is present in [m] (value may be null).
Object? valueAt(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    if (m.containsKey(k)) return m[k];
  }
  return null;
}

double? numAt(Map<String, dynamic> m, List<String> keys) {
  final v = valueAt(m, keys);
  return v == null ? null : (v as num).toDouble();
}

void expectClose(double? actual, Object? expected, double tol, String what) {
  if (expected == null) {
    expect(actual, isNull, reason: '$what should be null');
  } else {
    expect(actual, isNotNull, reason: '$what should not be null');
    expect(actual, closeTo((expected as num).toDouble(), tol), reason: what);
  }
}
