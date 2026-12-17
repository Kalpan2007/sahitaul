import 'dart:async';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Singleton database helper for SahiTaul app.
/// Manages the SQLite database with 3 tables: phone_profile, bills, scale_checks.
class DatabaseHelper {
  DatabaseHelper._privateConstructor();
  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();

  static const String _databaseName = 'sahitaul.db';
  static const int _databaseVersion = 1;

  static const String _tablePhoneProfile = 'phone_profile';
  static const String _tableBills = 'bills';
  static const String _tableScaleChecks = 'scale_checks';

  Database? _database;

  /// Returns the database instance, initializing if needed.
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Initializes the database, creating tables if they don't exist.
  Future<Database> _initDatabase() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final path = join(documentsDirectory.path, _databaseName);

    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Creates the 3 tables on first database creation.
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tablePhoneProfile (
        id INTEGER PRIMARY KEY,
        weight_grams REAL NOT NULL,
        device_label TEXT,
        language_code TEXT,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $_tableBills (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_name TEXT NOT NULL,
        weight_grams REAL NOT NULL,
        rate_per_kg REAL NOT NULL,
        total_amount REAL NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $_tableScaleChecks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        phone_weight REAL NOT NULL,
        step_size REAL NOT NULL,
        reading_a REAL NOT NULL,
        reading_g REAL NOT NULL,
        reading_t REAL NOT NULL,
        rate_per_kg REAL NOT NULL DEFAULT 0,
        goods_weight REAL NOT NULL DEFAULT 0,
        factor_k REAL NOT NULL,
        offset_b REAL NOT NULL,
        status TEXT NOT NULL,
        confirmed_twice INTEGER NOT NULL,
        estimated_overcharge REAL,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  /// Handles database migrations for future versions.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Future migrations will be handled here.
    // For now, version 1 is the initial version.
    // Example migration pattern:
    // if (oldVersion < 2) {
    //   await db.execute('ALTER TABLE $_tablePhoneProfile ADD COLUMN new_column TEXT');
    // }
  }

  /// Closes the database connection.
  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }
}