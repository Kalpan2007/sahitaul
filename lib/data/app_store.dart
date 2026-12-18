// Storage interface, with a SQLite version for the app and an in-memory
// version for widget tests. Only structured rows are stored: never camera
// frames or audio (CLAUDE.md §4.5).

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

abstract class AppStore {
  Future<PhoneProfile?> loadProfile();
  Future<void> saveProfile(int weightGrams, String? note);

  Future<String?> getSetting(String key);
  Future<void> setSetting(String key, String value);

  Future<int> insertBill(BillRecord bill);
  Future<List<BillRecord>> listBills({int? limit});
  Future<double> totalSpent();

  Future<int> insertScaleCheck(ScaleCheckRecord check);
  Future<List<ScaleCheckRecord>> listScaleChecks({int? limit});
}

/// SQLite storage, schema from PRD §10.
class SqliteStore implements AppStore {
  SqliteStore._(this._db);
  final Database _db;

  static const _version = 2;

  static Future<SqliteStore> open({String name = 'sahitaul.db'}) async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, name),
      version: _version,
      onCreate: (db, _) => _create(db),
      // Version 1 used a different, pre-PRD schema with prototype data only.
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          for (final t in ['phone_profile', 'bills', 'scale_checks']) {
            await db.execute('DROP TABLE IF EXISTS $t');
          }
          await _create(db);
        }
      },
    );
    return SqliteStore._(db);
  }

  static Future<void> _create(Database db) async {
    await db.execute('''
      CREATE TABLE phone_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        weight_g INTEGER NOT NULL,
        note TEXT,
        updated_at INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE bills (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item TEXT,
        weight_g REAL NOT NULL,
        rate_per_kg REAL NOT NULL,
        total_rupees REAL NOT NULL,
        weight_source TEXT NOT NULL
          CHECK (weight_source IN ('camera','voice','keypad')),
        created_at INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE scale_checks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        p_g REAL NOT NULL, a_g REAL NOT NULL, g_g REAL NOT NULL,
        t_g REAL NOT NULL,
        step_g INTEGER NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('GREEN','YELLOW','RED')),
        confirmed INTEGER NOT NULL DEFAULT 0,
        k REAL NOT NULL, b REAL NOT NULL,
        est_weight_g REAL,
        overcharge_rupees REAL,
        created_at INTEGER NOT NULL
      )''');
    // Not in PRD §10: small key/value settings (language, display unit).
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )''');
  }

  @override
  Future<PhoneProfile?> loadProfile() async {
    final rows = await _db.query('phone_profile', where: 'id = 1');
    if (rows.isEmpty) return null;
    final r = rows.first;
    return PhoneProfile(
      weightGrams: r['weight_g'] as int,
      note: r['note'] as String?,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at'] as int),
    );
  }

  @override
  Future<void> saveProfile(int weightGrams, String? note) async {
    await _db.insert('phone_profile', {
      'id': 1,
      'weight_g': weightGrams,
      'note': note,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<String?> getSetting(String key) async {
    final rows = await _db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  @override
  Future<void> setSetting(String key, String value) async {
    await _db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<int> insertBill(BillRecord bill) => _db.insert('bills', bill.toRow());

  @override
  Future<List<BillRecord>> listBills({int? limit}) async {
    final rows = await _db.query(
      'bills',
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(BillRecord.fromRow).toList();
  }

  @override
  Future<double> totalSpent() async {
    final rows = await _db.rawQuery(
      'SELECT COALESCE(SUM(total_rupees), 0) AS t FROM bills',
    );
    return (rows.first['t'] as num).toDouble();
  }

  @override
  Future<int> insertScaleCheck(ScaleCheckRecord check) =>
      _db.insert('scale_checks', check.toRow());

  @override
  Future<List<ScaleCheckRecord>> listScaleChecks({int? limit}) async {
    final rows = await _db.query(
      'scale_checks',
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(ScaleCheckRecord.fromRow).toList();
  }
}

/// In-memory storage for tests.
class MemoryStore implements AppStore {
  PhoneProfile? profile;
  final Map<String, String> settings = {};
  final List<BillRecord> bills = [];
  final List<ScaleCheckRecord> checks = [];

  @override
  Future<PhoneProfile?> loadProfile() async => profile;

  @override
  Future<void> saveProfile(int weightGrams, String? note) async {
    profile = PhoneProfile(
      weightGrams: weightGrams,
      note: note,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<String?> getSetting(String key) async => settings[key];

  @override
  Future<void> setSetting(String key, String value) async =>
      settings[key] = value;

  @override
  Future<int> insertBill(BillRecord bill) async {
    bills.insert(0, bill);
    return bills.length;
  }

  @override
  Future<List<BillRecord>> listBills({int? limit}) async =>
      bills.take(limit ?? bills.length).toList();

  @override
  Future<double> totalSpent() async =>
      bills.fold<double>(0, (sum, b) => sum + b.totalRupees);

  @override
  Future<int> insertScaleCheck(ScaleCheckRecord check) async {
    checks.insert(0, check);
    return checks.length;
  }

  @override
  Future<List<ScaleCheckRecord>> listScaleChecks({int? limit}) async =>
      checks.take(limit ?? checks.length).toList();
}
