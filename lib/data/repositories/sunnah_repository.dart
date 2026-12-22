import 'package:sqflite/sqflite.dart';

import '../../domain/models/sunnah_models.dart';
import '../local/app_database.dart';

/// CRUD for the `daily_sunnahs` table. A row means "completed"; removing the
/// row means "not completed". No reminders or Qada logic ever touch this table.
class SunnahRepository {
  SunnahRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Database> _db() => _database.database;

  Future<Map<SunnahType, DailySunnahEntry>> getByDateKey(
    String dateKey,
  ) async {
    final db = await _db();
    final rows = await db.query(
      'daily_sunnahs',
      where: 'date_key = ?',
      whereArgs: [dateKey],
    );
    return _entriesFromRows(rows);
  }

  Future<Map<String, Map<SunnahType, DailySunnahEntry>>> getBetween(
    String startKey,
    String endKey,
  ) async {
    final db = await _db();
    final rows = await db.query(
      'daily_sunnahs',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startKey, endKey],
      orderBy: 'date_key ASC',
    );
    final result = <String, Map<SunnahType, DailySunnahEntry>>{};
    for (final row in rows) {
      final entry = DailySunnahEntry.tryFromMap(row);
      if (entry == null) continue;
      _putEntry(
        result.putIfAbsent(entry.dateKey, () => {}),
        entry,
        legacyIshraq: row['sunnah_key'] == _legacyIshraqKey,
      );
    }
    return result;
  }

  /// Inserts the row if absent, deletes it if present. Returns the new state.
  Future<bool> toggle(
    String dateKey,
    SunnahType sunnah, {
    required int defaultRakahs,
    DateTime? now,
  }) async {
    final db = await _db();
    final existing = await db.query(
      'daily_sunnahs',
      columns: ['sunnah_key'],
      where: sunnah == SunnahType.duha
          ? 'date_key = ? AND sunnah_key IN (?, ?)'
          : 'date_key = ? AND sunnah_key = ?',
      whereArgs: sunnah == SunnahType.duha
          ? [dateKey, sunnah.dbKey, _legacyIshraqKey]
          : [dateKey, sunnah.dbKey],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      await remove(dateKey, sunnah);
      return false;
    }
    final instant = now ?? DateTime.now();
    await db.insert(
      'daily_sunnahs',
      DailySunnahEntry(
        dateKey: dateKey,
        sunnah: sunnah,
        rakahs: defaultRakahs.clamp(sunnah.minRakahs, sunnah.maxRakahs),
        completedAt: instant,
        updatedAt: instant,
      ).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  /// Sets (or creates) the completed rak'ah count for the day.
  Future<void> upsertRakahs(
    String dateKey,
    SunnahType sunnah,
    int rakahs, {
    DateTime? now,
  }) async {
    final db = await _db();
    final instant = now ?? DateTime.now();
    await db.insert(
      'daily_sunnahs',
      DailySunnahEntry(
        dateKey: dateKey,
        sunnah: sunnah,
        rakahs: rakahs.clamp(sunnah.minRakahs, sunnah.maxRakahs),
        completedAt: instant,
        updatedAt: instant,
      ).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (sunnah == SunnahType.duha) {
      await db.delete(
        'daily_sunnahs',
        where: 'date_key = ? AND sunnah_key = ?',
        whereArgs: [dateKey, _legacyIshraqKey],
      );
    }
  }

  Future<void> remove(String dateKey, SunnahType sunnah) async {
    final db = await _db();
    await db.delete(
      'daily_sunnahs',
      where: sunnah == SunnahType.duha
          ? 'date_key = ? AND sunnah_key IN (?, ?)'
          : 'date_key = ? AND sunnah_key = ?',
      whereArgs: sunnah == SunnahType.duha
          ? [dateKey, sunnah.dbKey, _legacyIshraqKey]
          : [dateKey, sunnah.dbKey],
    );
  }

  Map<SunnahType, DailySunnahEntry> _entriesFromRows(
    List<Map<String, Object?>> rows,
  ) {
    final result = <SunnahType, DailySunnahEntry>{};
    for (final row in rows) {
      final entry = DailySunnahEntry.tryFromMap(row);
      if (entry == null) continue;
      _putEntry(
        result,
        entry,
        legacyIshraq: row['sunnah_key'] == _legacyIshraqKey,
      );
    }
    return result;
  }

  /// Prefer a real Duha row when an older Ishraq row maps onto the same prayer.
  void _putEntry(
    Map<SunnahType, DailySunnahEntry> target,
    DailySunnahEntry entry, {
    required bool legacyIshraq,
  }) {
    if (legacyIshraq && target.containsKey(SunnahType.duha)) return;
    target[entry.sunnah] = entry;
  }

  static const _legacyIshraqKey = 'ishraq';
}
