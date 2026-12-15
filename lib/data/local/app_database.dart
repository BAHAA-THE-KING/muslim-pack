import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/enums.dart';

/// Multi-isolate-safe SQLite database using WAL journaling.
///
/// The main isolate opens the database with `singleInstance: true`; headless
/// background isolates (notification actions / Workmanager) open it with
/// `singleInstance: false` and **must never close it** because sqflite shares
/// the native connection across isolates.
///
/// **App updates never wipe user data.** The file name and Android
/// `applicationId` stay stable across releases. Schema bumps only run
/// additive [onUpgrade] migrations (CREATE TABLE IF NOT EXISTS / new indexes).
/// [deleteDatabaseFile] is for tests only — never call it from production code.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String dbFileName = 'muslim_pack.db';
  static const int schemaVersion = 2;

  Database? _database;
  String? _explicitPath;

  /// Overrides the database path (used by tests).
  void usePath(String path) {
    _explicitPath = path;
  }

  Future<String> resolvePath({String? path}) async {
    if (path != null) {
      _explicitPath = path;
    }
    if (_explicitPath != null) return _explicitPath!;
    final directory = await getDatabasesPath();
    return p.join(directory, dbFileName);
  }

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;
    final path = await resolvePath();
    return _database = await _open(path, singleInstance: true);
  }

  /// Path of the main database file (after initialization).
  Future<String> get path async => resolvePath();

  Future<void> initMain({String? path}) async {
    final resolved = await resolvePath(path: path);
    final existing = _database;
    if (existing != null && existing.isOpen) return;
    _database = await _open(resolved, singleInstance: true);
  }

  /// Opens a connection for a headless background isolate. Never close this.
  Future<Database> openForBackgroundIsolate() async {
    final path = await resolvePath();
    return _open(path, singleInstance: false);
  }

  /// Adopts a background connection as this isolate's database, so regular
  /// repositories can be used inside Workmanager / notification callbacks.
  Future<void> initBackground() async {
    final existing = _database;
    if (existing != null && existing.isOpen) return;
    _database = await openForBackgroundIsolate();
  }

  Future<Database> _open(
    String path, {
    required bool singleInstance,
  }) async {
    final parent = Directory(p.dirname(path));
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    return openDatabase(
      path,
      version: schemaVersion,
      singleInstance: singleInstance,
      onConfigure: (db) async {
        await db.setJournalMode('WAL');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      // Never drop or recreate on a lower APK version; keep existing rows.
      onDowngrade: (db, oldVersion, newVersion) async {},
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE daily_prayers (
        date_key TEXT NOT NULL,
        prayer TEXT NOT NULL,
        status TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        window_end_at TEXT NOT NULL,
        completed_at TEXT,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (date_key, prayer)
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_daily_prayers_missed
        ON daily_prayers (prayer, status, date_key ASC)
    ''');

    await db.execute('''
      CREATE TABLE custom_debts (
        prayer TEXT PRIMARY KEY,
        count INTEGER NOT NULL DEFAULT 0 CHECK (count >= 0),
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE qada_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        prayer TEXT NOT NULL,
        resolved_source TEXT NOT NULL,
        resolved_date_key TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_qada_logs_created
        ON qada_logs (created_at DESC)
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    final now = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final prayer in PrayerType.values) {
      batch.insert('custom_debts', {
        'prayer': prayer.dbKey,
        'count': 0,
        'updated_at': now,
      });
    }
    await batch.commit(noResult: true);

    await _createSunnahTables(db);
  }

  /// Creates the v2 Sunnah tables. Shared by fresh installs and upgrades so the
  /// schema stays identical in both paths.
  Future<void> _createSunnahTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_sunnahs (
        date_key TEXT NOT NULL,
        sunnah_key TEXT NOT NULL,
        rakahs INTEGER NOT NULL DEFAULT 2 CHECK (rakahs > 0),
        completed_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (date_key, sunnah_key)
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_daily_sunnahs_date
        ON daily_sunnahs (date_key ASC)
    ''');
  }

  /// Additive-only migrations. Never DELETE / DROP user tables or rows here.
  Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createSunnahTables(db);
    }
  }

  /// Closes the main connection. Safe to call in tests; never call this from a
  /// background isolate.
  Future<void> close() async {
    final existing = _database;
    _database = null;
    if (existing != null && existing.isOpen) {
      await existing.close();
    }
  }

  /// Deletes the database file (tests only).
  Future<void> deleteDatabaseFile() async {
    await close();
    final path = await resolvePath();
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
    for (final suffix in ['-wal', '-shm']) {
      final side = File('$path$suffix');
      if (await side.exists()) {
        await side.delete();
      }
    }
  }
}
