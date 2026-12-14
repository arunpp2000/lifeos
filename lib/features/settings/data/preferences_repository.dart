import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

/// Key/value store on top of the `preferences` table.
class PreferencesRepository {
  PreferencesRepository(this._db);

  final AppDatabase _db;

  Future<Map<String, String>> readAll() async {
    final rows = await _db.select(_db.preferences).get();
    return {for (final r in rows) r.key: r.value};
  }

  Future<String?> read(String key) async {
    final row = await (_db.select(_db.preferences)..where((p) => p.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Stream<String?> watch(String key) {
    return (_db.select(_db.preferences)..where((p) => p.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  Future<void> write(String key, String value) => writeAll({key: value});

  Future<void> writeAll(Map<String, String> values) async {
    await _db.batch((b) {
      for (final e in values.entries) {
        b.insert(
          _db.preferences,
          PreferencesCompanion(key: Value(e.key), value: Value(e.value)),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> remove(String key) async {
    await (_db.delete(_db.preferences)..where((p) => p.key.equals(key))).go();
  }
}

/// Preference keys written outside [AppSettings] (e.g. by background jobs).
abstract final class PrefKeys {
  static const lastSyncAt = 'sys.lastSyncAt';
  static const dailyReviewShownOn = 'sys.dailyReviewShownOn';
  static const appBlockRules = 'sys.appBlockRules';
}
