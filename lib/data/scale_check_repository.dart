import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';

/// Model class for a scale check entry.
class ScaleCheck {
  final int? id;
  final double phoneWeight;
  final double stepSize;
  final double readingA;
  final double readingG;
  final double readingT;
  final double ratePerKg;
  final double goodsWeight;
  final double factorK;
  final double offsetB;
  final String status; // 'green', 'yellow', 'red'
  final bool confirmedTwice;
  final double estimatedOvercharge;
  final DateTime createdAt;

  ScaleCheck({
    this.id,
    required this.phoneWeight,
    required this.stepSize,
    required this.readingA,
    required this.readingG,
    required this.readingT,
    required this.ratePerKg,
    required this.goodsWeight,
    required this.factorK,
    required this.offsetB,
    required this.status,
    required this.confirmedTwice,
    required this.estimatedOvercharge,
    required this.createdAt,
  });

  /// Creates a ScaleCheck from a database row map.
  factory ScaleCheck.fromMap(Map<String, dynamic> map) {
    return ScaleCheck(
      id: map['id'] as int?,
      phoneWeight: (map['phone_weight'] as num).toDouble(),
      stepSize: (map['step_size'] as num).toDouble(),
      readingA: (map['reading_a'] as num).toDouble(),
      readingG: (map['reading_g'] as num).toDouble(),
      readingT: (map['reading_t'] as num).toDouble(),
      ratePerKg: (map['rate_per_kg'] as num).toDouble(),
      goodsWeight: (map['goods_weight'] as num).toDouble(),
      factorK: (map['factor_k'] as num).toDouble(),
      offsetB: (map['offset_b'] as num).toDouble(),
      status: map['status'] as String,
      confirmedTwice: (map['confirmed_twice'] as int) == 1,
      estimatedOvercharge: map['estimated_overcharge'] != null
          ? (map['estimated_overcharge'] as num).toDouble()
          : 0.0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  /// Converts ScaleCheck to a map for database insertion.
  Map<String, dynamic> toMap() {
    return {
      'phone_weight': phoneWeight,
      'step_size': stepSize,
      'reading_a': readingA,
      'reading_g': readingG,
      'reading_t': readingT,
      'rate_per_kg': ratePerKg,
      'goods_weight': goodsWeight,
      'factor_k': factorK,
      'offset_b': offsetB,
      'status': status,
      'confirmed_twice': confirmedTwice ? 1 : 0,
      'estimated_overcharge': estimatedOvercharge,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  @override
  String toString() {
    return 'ScaleCheck(id: $id, phoneWeight: $phoneWeight, stepSize: $stepSize, '
        'readingA: $readingA, readingG: $readingG, readingT: $readingT, '
        'ratePerKg: $ratePerKg, goodsWeight: $goodsWeight, factorK: $factorK, '
        'offsetB: $offsetB, status: $status, confirmedTwice: $confirmedTwice, '
        'estimatedOvercharge: $estimatedOvercharge, createdAt: $createdAt)';
  }
}

/// Repository for scale check operations.
class ScaleCheckRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  /// Inserts a new scale check and returns the auto-generated ID.
  Future<int> insertCheck(ScaleCheck check) async {
    final db = await _dbHelper.database;
    return await db.insert(
      'scale_checks',
      check.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Deletes a scale check by ID.
  Future<void> deleteCheck(int id) async {
    final db = await _dbHelper.database;
    await db.delete(
      'scale_checks',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Retrieves all scale checks, optionally limited to the most recent [limit] entries.
  /// Returns checks ordered by created_at descending (newest first).
  Future<List<ScaleCheck>> getAllChecks({int? limit}) async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'scale_checks',
      orderBy: 'created_at DESC',
      limit: limit,
    );

    return results.map((map) => ScaleCheck.fromMap(map)).toList();
  }

  /// Retrieves the count of all scale checks.
  Future<int> getCheckCount() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM scale_checks');
    return (result.first['count'] as num).toInt();
  }

  /// Retrieves scale checks filtered by status.
  Future<List<ScaleCheck>> getChecksByStatus(String status, {int? limit}) async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'scale_checks',
      where: 'status = ?',
      whereArgs: [status],
      orderBy: 'created_at DESC',
      limit: limit,
    );

    return results.map((map) => ScaleCheck.fromMap(map)).toList();
  }

  /// Gets statistics about scale checks.
  Future<Map<String, int>> getStatusCounts() async {
    final db = await _dbHelper.database;
    final results = await db.rawQuery('''
      SELECT status, COUNT(*) as count
      FROM scale_checks
      GROUP BY status
    ''');

    final counts = <String, int>{};
    for (final row in results) {
      counts[row['status'] as String] = (row['count'] as num).toInt();
    }

    return counts;
  }
}