// Plain data rows stored on the phone. No Flutter imports.

import '../core/scale_check.dart';

/// Where a bill's weight came from (PRD §10, `weight_source`).
enum WeightSource {
  camera,
  voice,
  keypad;

  static WeightSource fromName(String name) =>
      WeightSource.values.firstWhere((s) => s.name == name);
}

/// App language for labels and voice (PRD §9 Setup).
enum AppLanguage {
  english('en'),
  hindi('hi'),
  both('both');

  const AppLanguage(this.code);
  final String code;

  static AppLanguage fromCode(String? code) => AppLanguage.values.firstWhere(
    (l) => l.code == code,
    orElse: () => AppLanguage.both,
  );
}

/// How the shop's scale shows weight: `1.100` (kg) or `1100` (g).
enum DisplayUnit {
  grams('g'),
  kilograms('kg');

  const DisplayUnit(this.code);
  final String code;

  static DisplayUnit fromCode(String? code) => DisplayUnit.values.firstWhere(
    (u) => u.code == code,
    orElse: () => DisplayUnit.grams,
  );
}

class PhoneProfile {
  final int weightGrams;
  final String? note;
  final DateTime updatedAt;

  const PhoneProfile({
    required this.weightGrams,
    this.note,
    required this.updatedAt,
  });
}

class BillRecord {
  final int? id;
  final String? item;
  final double weightGrams;
  final double ratePerKg;
  final double totalRupees;
  final WeightSource weightSource;
  final DateTime createdAt;

  const BillRecord({
    this.id,
    this.item,
    required this.weightGrams,
    required this.ratePerKg,
    required this.totalRupees,
    required this.weightSource,
    required this.createdAt,
  });

  Map<String, Object?> toRow() => {
    'item': item,
    'weight_g': weightGrams,
    'rate_per_kg': ratePerKg,
    'total_rupees': totalRupees,
    'weight_source': weightSource.name,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory BillRecord.fromRow(Map<String, Object?> r) => BillRecord(
    id: r['id'] as int?,
    item: r['item'] as String?,
    weightGrams: (r['weight_g'] as num).toDouble(),
    ratePerKg: (r['rate_per_kg'] as num).toDouble(),
    totalRupees: (r['total_rupees'] as num).toDouble(),
    weightSource: WeightSource.fromName(r['weight_source'] as String),
    createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
  );
}

class ScaleCheckRecord {
  final int? id;
  final double phoneWeight;
  final double readingA;
  final double readingG;
  final double readingT;
  final int stepGrams;
  final ScaleStatus status;

  /// True only for a RED confirmed by a second RED test.
  final bool confirmed;
  final double k;
  final double b;
  final double? estimatedWeight;
  final double? overchargeRupees;
  final DateTime createdAt;

  const ScaleCheckRecord({
    this.id,
    required this.phoneWeight,
    required this.readingA,
    required this.readingG,
    required this.readingT,
    required this.stepGrams,
    required this.status,
    required this.confirmed,
    required this.k,
    required this.b,
    this.estimatedWeight,
    this.overchargeRupees,
    required this.createdAt,
  });

  /// Builds a row from the final verdict of one or two tests.
  factory ScaleCheckRecord.fromVerdict(FinalVerdict v, DateTime now) {
    final r = v.shown;
    final yellowFinal = v.status == ScaleStatus.yellow;
    return ScaleCheckRecord(
      phoneWeight: r.input.phoneWeight,
      readingA: r.input.readingA,
      readingG: r.input.readingG,
      readingT: r.input.readingT,
      stepGrams: r.input.step.round(),
      status: v.status,
      confirmed: v.isConfirmedRed,
      k: r.k!,
      b: r.b!,
      estimatedWeight: yellowFinal ? null : r.estimatedRealWeight,
      overchargeRupees: yellowFinal ? null : r.overchargeRupees,
      createdAt: now,
    );
  }

  Map<String, Object?> toRow() => {
    'p_g': phoneWeight,
    'a_g': readingA,
    'g_g': readingG,
    't_g': readingT,
    'step_g': stepGrams,
    'status': status.code,
    'confirmed': confirmed ? 1 : 0,
    'k': k,
    'b': b,
    'est_weight_g': estimatedWeight,
    'overcharge_rupees': overchargeRupees,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory ScaleCheckRecord.fromRow(Map<String, Object?> r) => ScaleCheckRecord(
    id: r['id'] as int?,
    phoneWeight: (r['p_g'] as num).toDouble(),
    readingA: (r['a_g'] as num).toDouble(),
    readingG: (r['g_g'] as num).toDouble(),
    readingT: (r['t_g'] as num).toDouble(),
    stepGrams: r['step_g'] as int,
    status: ScaleStatus.fromCode(r['status'] as String),
    confirmed: (r['confirmed'] as int) == 1,
    k: (r['k'] as num).toDouble(),
    b: (r['b'] as num).toDouble(),
    estimatedWeight: (r['est_weight_g'] as num?)?.toDouble(),
    overchargeRupees: (r['overcharge_rupees'] as num?)?.toDouble(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
  );
}
