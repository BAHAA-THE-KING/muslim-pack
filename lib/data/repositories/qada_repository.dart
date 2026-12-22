import 'package:sqflite/sqflite.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/qada_models.dart';
import '../local/app_database.dart';
import 'prayer_repository.dart';

/// Ownership boundary for the Qada debt queue. Every mutation that touches the
/// debt balance also writes an audit row to `qada_logs`.
class QadaRepository {
  QadaRepository({
    AppDatabase? database,
    PrayerRepository? prayerRepository,
  }) : _database = database ?? AppDatabase.instance,
       _prayerRepository = prayerRepository ?? PrayerRepository();

  final AppDatabase _database;
  final PrayerRepository _prayerRepository;

  Future<QadaGlobalSummary> getSummary({DateTime? now}) async {
    final db = await _database.database;
    final customized = await db.query('custom_debts');
    final custom = <PrayerType, int>{
      for (final row in customized)
        if (PrayerType.tryFromDbKey(row['prayer'] as String) != null)
          PrayerType.tryFromDbKey(row['prayer'] as String)!:
              (row['count'] as int?) ?? 0,
    };
    final missed = await _prayerRepository.countMissedByPrayer();
    final missedEntries = await _prayerRepository.listMissed();

    final logRows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM qada_logs');
    final completedLogs = (logRows.first['cnt'] as int?) ?? 0;

    final current = (now ?? DateTime.now()).toUtc();
    final weekAgo = current.subtract(const Duration(days: 7));
    final recentRows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM qada_logs WHERE created_at >= ?',
      [weekAgo.toIso8601String()],
    );
    final recentCount = (recentRows.first['cnt'] as int?) ?? 0;

    return QadaGlobalSummary(
      items: [
        for (final prayer in PrayerType.values)
          PrayerDebtItem(
            prayer: prayer,
            customCount: custom[prayer] ?? 0,
            calendarMissedCount: missed[prayer] ?? 0,
          ),
      ],
      completedQadaLogs: completedLogs,
      recentDailyPace: (recentCount / 7).ceil(),
      missedEntries: missedEntries,
    );
  }

  Future<int> getCustomCount(PrayerType prayer) async {
    final db = await _database.database;
    final rows = await db.query(
      'custom_debts',
      where: 'prayer = ?',
      whereArgs: [prayer.dbKey],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return (rows.first['count'] as int?) ?? 0;
  }

  Future<void> setCustomDebt(PrayerType prayer, int count) async {
    final db = await _database.database;
    final safeCount = count < 0 ? 0 : count;
    await db.insert('custom_debts', {
      'prayer': prayer.dbKey,
      'count': safeCount,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Writes every prayer's custom debt in one transaction so UI sheets can
  /// save without firing five separate provider invalidations.
  Future<void> setAllCustomDebts(Map<PrayerType, int> counts) async {
    final db = await _database.database;
    final updatedAt = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final prayer in PrayerType.values) {
        final safeCount = (counts[prayer] ?? 0) < 0 ? 0 : (counts[prayer] ?? 0);
        await txn.insert('custom_debts', {
          'prayer': prayer.dbKey,
          'count': safeCount,
          'updated_at': updatedAt,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> addCustomDebt(PrayerType prayer, int delta) async {
    final db = await _database.database;
    final current = await getCustomCount(prayer);
    await db.insert('custom_debts', {
      'prayer': prayer.dbKey,
      'count': (current + delta) < 0 ? 0 : current + delta,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Qada tab `-1` button. Decrements a custom balance first, otherwise heals
  /// the oldest missed calendar day.
  Future<QadaPayResult> payOneQada(PrayerType prayer, {DateTime? now}) async {
    final instant = now ?? DateTime.now();
    final db = await _database.database;

    return db.transaction((txn) async {
      final rows = await txn.query(
        'custom_debts',
        where: 'prayer = ?',
        whereArgs: [prayer.dbKey],
        limit: 1,
      );
      final customCount = rows.isEmpty
          ? 0
          : ((rows.first['count'] as int?) ?? 0);
      final missed = await _prayerRepository.countMissedByPrayer(executor: txn);

      if (customCount > 0) {
        await txn.update(
          'custom_debts',
          {
            'count': customCount - 1,
            'updated_at': instant.toIso8601String(),
          },
          where: 'prayer = ?',
          whereArgs: [prayer.dbKey],
        );
        await txn.insert('qada_logs', {
          'prayer': prayer.dbKey,
          'resolved_source': QadaResolvedSource.custom.dbKey,
          'resolved_date_key': null,
          'created_at': instant.toIso8601String(),
        });
        return QadaPayResult(
          prayer: prayer,
          source: QadaResolvedSource.custom,
          remainingTotal:
              (customCount - 1) + (missed[prayer] ?? 0),
        );
      }

      final healed = await _prayerRepository.healOldestMissed(
        prayer,
        now: instant,
        executor: txn,
      );
      if (healed == null) {
        return QadaPayResult.noneRemaining(prayer);
      }
      await txn.insert('qada_logs', {
        'prayer': prayer.dbKey,
        'resolved_source': QadaResolvedSource.calendar.dbKey,
        'resolved_date_key': healed,
        'created_at': instant.toIso8601String(),
      });
      return QadaPayResult(
        prayer: prayer,
        source: QadaResolvedSource.calendar,
        healedDateKey: healed,
        remainingTotal: (missed[prayer] ?? 1) - 1,
      );
    });
  }

  /// Makes up one dated missed prayer without touching the custom balance.
  Future<QadaPayResult> paySpecificCalendarMissed({
    required String dateKey,
    required PrayerType prayer,
    DateTime? now,
  }) async {
    final instant = now ?? DateTime.now();
    final db = await _database.database;

    return db.transaction((txn) async {
      final rows = await txn.query(
        'daily_prayers',
        where: 'date_key = ? AND prayer = ?',
        whereArgs: [dateKey, prayer.dbKey],
        limit: 1,
      );
      if (rows.isEmpty ||
          rows.first['status'] != PrayerStatus.missed.dbKey) {
        return QadaPayResult.noneRemaining(prayer);
      }

      await txn.update(
        'daily_prayers',
        {
          'status': PrayerStatus.qadaDone.dbKey,
          'completed_at': instant.toIso8601String(),
          'updated_at': instant.toIso8601String(),
        },
        where: 'date_key = ? AND prayer = ?',
        whereArgs: [dateKey, prayer.dbKey],
      );
      await txn.insert('qada_logs', {
        'prayer': prayer.dbKey,
        'resolved_source': QadaResolvedSource.calendar.dbKey,
        'resolved_date_key': dateKey,
        'created_at': instant.toIso8601String(),
      });
      final missed = await _prayerRepository.countMissedByPrayer(executor: txn);
      return QadaPayResult(
        prayer: prayer,
        source: QadaResolvedSource.calendar,
        healedDateKey: dateKey,
        remainingTotal: missed[prayer] ?? 0,
      );
    });
  }

  /// Resolves a single specific missed day, either as an on-time correction or
  /// as a fresh Qada for that date.
  Future<void> resolveSpecificMissedPrayer({
    required String dateKey,
    required PrayerType prayer,
    required SpecificResolveMode mode,
    required DateTime scheduledAt,
    required DateTime windowEndAt,
    DateTime? now,
  }) async {
    final instant = now ?? DateTime.now();
    final db = await _database.database;

    await db.transaction((txn) async {
      final existing = await txn.query(
        'daily_prayers',
        where: 'date_key = ? AND prayer = ?',
        whereArgs: [dateKey, prayer.dbKey],
        limit: 1,
      );

      if (existing.isEmpty) {
        await txn.insert('daily_prayers', {
          'date_key': dateKey,
          'prayer': prayer.dbKey,
          'status': mode == SpecificResolveMode.prayedOnTimeCorrection
              ? PrayerStatus.doneOnTime.dbKey
              : PrayerStatus.qadaDone.dbKey,
          'scheduled_at': scheduledAt.toIso8601String(),
          'window_end_at': windowEndAt.toIso8601String(),
          'completed_at': instant.toIso8601String(),
          'updated_at': instant.toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      } else {
        await txn.update(
          'daily_prayers',
          {
            'status': mode == SpecificResolveMode.prayedOnTimeCorrection
                ? PrayerStatus.doneOnTime.dbKey
                : PrayerStatus.qadaDone.dbKey,
            'completed_at': instant.toIso8601String(),
            'updated_at': instant.toIso8601String(),
          },
          where: 'date_key = ? AND prayer = ?',
          whereArgs: [dateKey, prayer.dbKey],
        );
      }

      if (mode == SpecificResolveMode.madeUpSpecificDayNow) {
        await txn.insert('qada_logs', {
          'prayer': prayer.dbKey,
          'resolved_source': QadaResolvedSource.calendar.dbKey,
          'resolved_date_key': dateKey,
          'created_at': instant.toIso8601String(),
        });
      }
    });
  }

  Future<QadaLogEntry?> latestLog({PrayerType? filterPrayer}) async {
    final db = await _database.database;
    final rows = await db.query(
      'qada_logs',
      where: filterPrayer == null ? null : 'prayer = ?',
      whereArgs: filterPrayer == null ? null : [filterPrayer.dbKey],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return QadaLogEntry.fromMap(rows.first);
  }

  Future<bool> canUndo({PrayerType? filterPrayer}) async {
    return (await latestLog(filterPrayer: filterPrayer)) != null;
  }

  Future<bool> undoLastQada({PrayerType? filterPrayer}) async {
    final db = await _database.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'qada_logs',
        where: filterPrayer == null ? null : 'prayer = ?',
        whereArgs: filterPrayer == null ? null : [filterPrayer.dbKey],
        orderBy: 'id DESC',
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final log = QadaLogEntry.fromMap(rows.first);

      if (log.resolvedSource == QadaResolvedSource.custom) {
        await txn.rawUpdate(
          'UPDATE custom_debts SET count = count + 1, updated_at = ? '
          'WHERE prayer = ?',
          [DateTime.now().toIso8601String(), log.prayer.dbKey],
        );
      } else if (log.resolvedDateKey != null) {
        await txn.update(
          'daily_prayers',
          {
            'status': PrayerStatus.missed.dbKey,
            'completed_at': null,
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: 'date_key = ? AND prayer = ?',
          whereArgs: [log.resolvedDateKey, log.prayer.dbKey],
        );
      }

      await txn.delete('qada_logs', where: 'id = ?', whereArgs: [log.id]);
      return true;
    });
  }

  Future<List<QadaLogEntry>> recentLogs({int limit = 20}) async {
    final db = await _database.database;
    final rows = await db.query(
      'qada_logs',
      orderBy: 'id DESC',
      limit: limit,
    );
    return rows.map(QadaLogEntry.fromMap).toList();
  }
}
