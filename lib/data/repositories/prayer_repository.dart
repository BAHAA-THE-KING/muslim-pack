import 'package:sqflite/sqflite.dart';

import '../../domain/models/daily_prayer_entry.dart';
import '../../domain/models/enums.dart';
import '../local/app_database.dart';

/// CRUD and aggregate queries for the `daily_prayers` table.
class PrayerRepository {
  PrayerRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Database> _db() => _database.database;

  Future<List<DailyPrayerEntry>> getByDateKey(String dateKey) async {
    final db = await _db();
    final rows = await db.query(
      'daily_prayers',
      where: 'date_key = ?',
      whereArgs: [dateKey],
    );
    return rows.map(DailyPrayerEntry.fromMap).toList();
  }

  Future<DailyPrayerEntry?> getEntry(
    String dateKey,
    PrayerType prayer,
  ) async {
    final db = await _db();
    final rows = await db.query(
      'daily_prayers',
      where: 'date_key = ? AND prayer = ?',
      whereArgs: [dateKey, prayer.dbKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DailyPrayerEntry.fromMap(rows.first);
  }

  Future<List<DailyPrayerEntry>> getBetween(
    String startKey,
    String endKey,
  ) async {
    final db = await _db();
    final rows = await db.query(
      'daily_prayers',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startKey, endKey],
      orderBy: 'date_key ASC, prayer ASC',
    );
    return rows.map(DailyPrayerEntry.fromMap).toList();
  }

  Future<Set<String>> existingKeys() async {
    final db = await _db();
    final rows = await db.query('daily_prayers', columns: ['date_key', 'prayer']);
    return {
      for (final row in rows) '${row['date_key']}|${row['prayer']}',
    };
  }

  Future<Set<String>> existingKeysBetween(
    String startKey,
    String endKey,
  ) async {
    final db = await _db();
    final rows = await db.query(
      'daily_prayers',
      columns: ['date_key', 'prayer'],
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startKey, endKey],
    );
    return {
      for (final row in rows) '${row['date_key']}|${row['prayer']}',
    };
  }

  Future<void> upsert(DailyPrayerEntry entry, {DatabaseExecutor? executor}) async {
    final db = executor ?? await _db();
    await db.insert(
      'daily_prayers',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertMissedBatch(
    List<DailyPrayerEntry> entries, {
    DatabaseExecutor? executor,
  }) async {
    if (entries.isEmpty) return;
    final db = executor ?? await _db();
    final batch = db.batch();
    for (final entry in entries) {
      batch.insert(
        'daily_prayers',
        entry.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Marks a prayer complete for the given day, inserting the row if needed.
  Future<void> markDone({
    required String dateKey,
    required PrayerType prayer,
    required DateTime scheduledAt,
    required DateTime windowEndAt,
    required DateTime now,
    PrayerStatus status = PrayerStatus.doneOnTime,
    DatabaseExecutor? executor,
  }) async {
    final entry = DailyPrayerEntry(
      dateKey: dateKey,
      prayer: prayer,
      status: status,
      scheduledAt: scheduledAt,
      windowEndAt: windowEndAt,
      completedAt: now,
      updatedAt: now,
    );
    await upsert(entry, executor: executor);
  }

  /// Background-isolate friendly variant operating on an explicit database.
  static Future<void> markDoneDirect(
    Database db, {
    required String dateKey,
    required PrayerType prayer,
    required DateTime now,
    required DateTime scheduledAt,
    required DateTime windowEndAt,
    PrayerStatus status = PrayerStatus.doneOnTime,
  }) async {
    await db.insert(
      'daily_prayers',
      DailyPrayerEntry(
        dateKey: dateKey,
        prayer: prayer,
        status: status,
        scheduledAt: scheduledAt,
        windowEndAt: windowEndAt,
        completedAt: now,
        updatedAt: now,
      ).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setStatus({
    required String dateKey,
    required PrayerType prayer,
    required PrayerStatus status,
    required DateTime now,
    bool clearCompletedAt = false,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await _db();
    await db.update(
      'daily_prayers',
      {
        'status': status.dbKey,
        if (clearCompletedAt) 'completed_at': null,
        'updated_at': now.toIso8601String(),
      },
      where: 'date_key = ? AND prayer = ?',
      whereArgs: [dateKey, prayer.dbKey],
    );
  }

  /// Deletes a row so its status is recomputed from prayer times.
  Future<void> deleteEntry(String dateKey, PrayerType prayer) async {
    final db = await _db();
    await db.delete(
      'daily_prayers',
      where: 'date_key = ? AND prayer = ?',
      whereArgs: [dateKey, prayer.dbKey],
    );
  }

  /// Missed calendar prayers, oldest day first. Same-day rows follow
  /// [PrayerType] order rather than the alphabetical prayer key.
  Future<List<DailyPrayerEntry>> listMissed({
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await _db();
    final rows = await db.query(
      'daily_prayers',
      where: 'status = ?',
      whereArgs: [PrayerStatus.missed.dbKey],
      orderBy: 'date_key ASC',
    );
    final entries = rows.map(DailyPrayerEntry.fromMap).toList();
    entries.sort((a, b) {
      final byDate = a.dateKey.compareTo(b.dateKey);
      if (byDate != 0) return byDate;
      return a.prayer.index.compareTo(b.prayer.index);
    });
    return entries;
  }

  Future<Map<PrayerType, int>> countMissedByPrayer({
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await _db();
    final rows = await db.rawQuery(
      "SELECT prayer, COUNT(*) AS cnt FROM daily_prayers "
      "WHERE status = 'missed' GROUP BY prayer",
    );
    final result = <PrayerType, int>{};
    for (final row in rows) {
      final prayer = PrayerType.tryFromDbKey(row['prayer'] as String);
      if (prayer != null) {
        result[prayer] = (row['cnt'] as int?) ?? 0;
      }
    }
    return result;
  }

  Future<String?> oldestMissedDateKey(
    PrayerType prayer, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await _db();
    final rows = await db.query(
      'daily_prayers',
      columns: ['date_key'],
      where: 'prayer = ? AND status = ?',
      whereArgs: [prayer.dbKey, PrayerStatus.missed.dbKey],
      orderBy: 'date_key ASC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['date_key'] as String;
  }

  Future<Map<String, int>> statusCountsBetween(
    String startKey,
    String endKey,
  ) async {
    final db = await _db();
    final rows = await db.rawQuery(
      'SELECT status, COUNT(*) AS cnt FROM daily_prayers '
      'WHERE date_key >= ? AND date_key <= ? GROUP BY status',
      [startKey, endKey],
    );
    return {
      for (final row in rows) row['status'] as String: (row['cnt'] as int?) ?? 0,
    };
  }

  Future<int> countDoneBetween(String startKey, String endKey) async {
    final db = await _db();
    final rows = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM daily_prayers "
      "WHERE date_key >= ? AND date_key <= ? AND status IN ('done_on_time','qada_done')",
      [startKey, endKey],
    );
    return (rows.first['cnt'] as int?) ?? 0;
  }

  /// Converts one `missed` calendar row into `qada_done` and returns the
  /// affected date key (or null when no row was changed).
  Future<String?> healOldestMissed(
    PrayerType prayer, {
    required DateTime now,
    DatabaseExecutor? executor,
  }) async {
    final dateKey = await oldestMissedDateKey(prayer, executor: executor);
    if (dateKey == null) return null;
    final db = executor ?? await _db();
    await db.update(
      'daily_prayers',
      {
        'status': PrayerStatus.qadaDone.dbKey,
        'completed_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      },
      where: 'date_key = ? AND prayer = ?',
      whereArgs: [dateKey, prayer.dbKey],
    );
    return dateKey;
  }
}
