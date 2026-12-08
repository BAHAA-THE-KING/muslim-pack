import 'package:sqflite/sqflite.dart';

import '../../domain/models/app_settings.dart';
import '../local/app_database.dart';

/// Reads/writes the single-row-per-key `app_settings` table.
class SettingsRepository {
  SettingsRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Map<String, String>> rawValues() async {
    final db = await _database.database;
    final rows = await db.query('app_settings');
    return {
      for (final row in rows)
        row['key'] as String: row['value'] as String,
    };
  }

  Future<AppSettings> getSettings() async {
    final raw = await rawValues();
    return AppSettings.fromMap({...AppSettings.defaultValues, ...raw});
  }

  Future<void> saveSettings(AppSettings settings, {DatabaseExecutor? executor}) async {
    final db = executor ?? await _database.database;
    final batch = db.batch();
    settings.toMap().forEach((key, value) {
      batch.insert('app_settings', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    await batch.commit(noResult: true);
  }

  Future<void> setValue(String key, String value) async {
    final db = await _database.database;
    await db.insert('app_settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> ensureDefaults() async {
    final db = await _database.database;
    final batch = db.batch();
    AppSettings.defaultValues.forEach((key, value) {
      batch.insert('app_settings', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
    await batch.commit(noResult: true);
  }
}
