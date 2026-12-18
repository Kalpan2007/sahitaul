import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';

/// Model class for phone profile data.
class PhoneProfile {
  final int id;
  final double weightGrams;
  final String? deviceLabel;
  final String languageCode;
  final DateTime updatedAt;

  PhoneProfile({
    required this.id,
    required this.weightGrams,
    this.deviceLabel,
    required this.languageCode,
    required this.updatedAt,
  });

  /// Creates a PhoneProfile from a database row map.
  factory PhoneProfile.fromMap(Map<String, dynamic> map) {
    return PhoneProfile(
      id: map['id'] as int,
      weightGrams: (map['weight_grams'] as num).toDouble(),
      deviceLabel: map['device_label'] as String?,
      languageCode: map['language_code'] as String,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
    );
  }

  /// Converts PhoneProfile to a map for database insertion.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'weight_grams': weightGrams,
      'device_label': deviceLabel,
      'language_code': languageCode,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  @override
  String toString() {
    return 'PhoneProfile(id: $id, weightGrams: $weightGrams, deviceLabel: $deviceLabel, languageCode: $languageCode, updatedAt: $updatedAt)';
  }
}

/// Repository for phone profile operations.
/// There is always exactly one row with id = 1.
class PhoneProfileRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  /// Saves or updates the phone profile.
  /// Uses upsert logic: inserts if not exists, updates if exists.
  Future<void> saveProfile({
    required double weightGrams,
    String? deviceLabel,
    required String languageCode,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      // Check if profile exists
      final existing = await txn.query(
        'phone_profile',
        where: 'id = ?',
        whereArgs: [1],
        limit: 1,
      );

      if (existing.isEmpty) {
        // Insert new profile with id = 1
        await txn.insert(
          'phone_profile',
          {
            'id': 1,
            'weight_grams': weightGrams,
            'device_label': deviceLabel,
            'language_code': languageCode,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } else {
        // Update existing profile
        await txn.update(
          'phone_profile',
          {
            'weight_grams': weightGrams,
            'device_label': deviceLabel,
            'language_code': languageCode,
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [1],
        );
      }
    });
  }

  /// Retrieves the phone profile.
  /// Returns null if not set up yet.
  Future<PhoneProfile?> getProfile() async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'phone_profile',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );

    if (results.isEmpty) {
      return null;
    }

    return PhoneProfile.fromMap(results.first);
  }

  /// Checks if a phone profile exists.
  Future<bool> hasProfile() async {
    final profile = await getProfile();
    return profile != null;
  }
}