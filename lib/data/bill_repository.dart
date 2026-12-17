import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';

/// Model class for a bill entry.
class Bill {
  final int? id;
  final String itemName;
  final double weightGrams;
  final double ratePerKg;
  final double totalAmount;
  final DateTime createdAt;

  Bill({
    this.id,
    required this.itemName,
    required this.weightGrams,
    required this.ratePerKg,
    required this.totalAmount,
    required this.createdAt,
  });

  /// Creates a Bill from a database row map.
  factory Bill.fromMap(Map<String, dynamic> map) {
    return Bill(
      id: map['id'] as int?,
      itemName: map['item_name'] as String,
      weightGrams: (map['weight_grams'] as num).toDouble(),
      ratePerKg: (map['rate_per_kg'] as num).toDouble(),
      totalAmount: (map['total_amount'] as num).toDouble(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  /// Converts Bill to a map for database insertion.
  Map<String, dynamic> toMap() {
    return {
      'item_name': itemName,
      'weight_grams': weightGrams,
      'rate_per_kg': ratePerKg,
      'total_amount': totalAmount,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  @override
  String toString() {
    return 'Bill(id: $id, itemName: $itemName, weightGrams: $weightGrams, ratePerKg: $ratePerKg, totalAmount: $totalAmount, createdAt: $createdAt)';
  }
}

/// Repository for bill operations.
class BillRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  /// Inserts a new bill and returns the auto-generated ID.
  Future<int> insertBill(Bill bill) async {
    final db = await _dbHelper.database;
    return await db.insert(
      'bills',
      bill.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Retrieves all bills, optionally limited to the most recent [limit] entries.
  /// Returns bills ordered by created_at descending (newest first).
  Future<List<Bill>> getAllBills({int? limit}) async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'bills',
      orderBy: 'created_at DESC',
      limit: limit,
    );

    return results.map((map) => Bill.fromMap(map)).toList();
  }

  /// Retrieves the total spending across all bills.
  Future<double> getTotalSpending() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT SUM(total_amount) as total FROM bills');

    if (result.isEmpty || result.first['total'] == null) {
      return 0.0;
    }

    return (result.first['total'] as num).toDouble();
  }

  /// Deletes a bill by ID.
  Future<int> deleteBill(int id) async {
    final db = await _dbHelper.database;
    return await db.delete(
      'bills',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Gets the count of all bills.
  Future<int> getBillCount() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM bills');
    return (result.first['count'] as num).toInt();
  }
}