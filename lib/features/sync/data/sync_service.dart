import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../settings/data/preferences_repository.dart';

class SyncResult {
  const SyncResult({required this.pulled, required this.pushed, required this.at});

  final int pulled;
  final int pushed;
  final DateTime at;
}

/// One synced table: maps rows <-> JSON documents under
/// `users/{uid}/{collection}/{id}`.
class _SyncTable<T extends Table, D> {
  _SyncTable(this.collection, this.table, this.fromJson);

  final String collection;
  final TableInfo<T, D> table;
  final Insertable<D> Function(Map<String, dynamic>) fromJson;

  String get _sql => table.actualTableName;

  Future<Map<String, dynamic>> _toJson(Map<String, dynamic> raw) async {
    final row = await table.map(raw);
    return (row as DataClass).toJson();
  }

  Future<List<Map<String, dynamic>>> changedSince(AppDatabase db, DateTime since) async {
    final rows = await db
        .customSelect(
          'SELECT * FROM $_sql WHERE updated_at > ?',
          variables: [Variable<DateTime>(since)],
          readsFrom: {table},
        )
        .get();
    return [for (final r in rows) await _toJson(r.data)];
  }

  Future<int?> localUpdatedAtMs(AppDatabase db, String id) async {
    final row = await db
        .customSelect('SELECT * FROM $_sql WHERE id = ?', variables: [Variable<String>(id)], readsFrom: {table})
        .getSingleOrNull();
    if (row == null) return null;
    return ((await _toJson(row.data))['updatedAt'] as num?)?.toInt();
  }

  Future<void> upsert(AppDatabase db, Map<String, dynamic> json) =>
      db.into(table).insertOnConflictUpdate(fromJson(json));
}

/// Offline-first, last-write-wins sync between Drift and Cloud Firestore.
///
/// * Every synced row carries `updatedAt` and a soft-delete flag.
/// * Pull: remote docs newer than the last sync replace older local rows.
/// * Push: local rows changed since the last sync are written to Firestore.
class SyncService {
  SyncService(this._db, this._firestore, this._prefs);

  final AppDatabase _db;
  final FirebaseFirestore _firestore;
  final PreferencesRepository _prefs;

  late final List<_SyncTable<Table, Object?>> _tables = [
    _SyncTable('task_categories', _db.taskCategories, TaskCategoryRow.fromJson),
    _SyncTable('tasks', _db.tasks, TaskRow.fromJson),
    _SyncTable('subtasks', _db.subtasks, SubtaskRow.fromJson),
    _SyncTable('focus_sessions', _db.focusSessions, FocusSessionRow.fromJson),
    _SyncTable('habits', _db.habits, HabitRow.fromJson),
    _SyncTable('habit_logs', _db.habitLogs, HabitLogRow.fromJson),
    _SyncTable('water_logs', _db.waterLogs, WaterLogRow.fromJson),
    _SyncTable('workouts', _db.workouts, WorkoutRow.fromJson),
    _SyncTable('medicines', _db.medicines, MedicineRow.fromJson),
    _SyncTable('medicine_logs', _db.medicineLogs, MedicineLogRow.fromJson),
    _SyncTable('money_transactions', _db.moneyTransactions, MoneyTransactionRow.fromJson),
  ];

  static const _batchLimit = 400;

  Future<DateTime> _lastSync() async {
    final raw = await _prefs.read(PrefKeys.lastSyncAt);
    final ms = int.tryParse(raw ?? '');
    return DateTime.fromMillisecondsSinceEpoch(ms ?? 0);
  }

  Future<SyncResult> sync(String uid) async {
    final since = await _lastSync();
    final startedAt = DateTime.now();
    final userDoc = _firestore.collection('users').doc(uid);
    var pulled = 0;
    var pushed = 0;

    for (final t in _tables) {
      final col = userDoc.collection(t.collection);

      // 1. Pull remote changes (last write wins).
      final pulledIds = <String>{};
      final snapshot = await col.where('updatedAt', isGreaterThan: since.millisecondsSinceEpoch).get();
      await _db.transaction(() async {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final remoteUpdated = (data['updatedAt'] as num?)?.toInt() ?? 0;
          final localUpdated = await t.localUpdatedAtMs(_db, doc.id);
          if (localUpdated != null && localUpdated >= remoteUpdated) continue;
          await t.upsert(_db, data);
          pulledIds.add(doc.id);
        }
      });
      pulled += pulledIds.length;

      // 2. Push local changes.
      final changed = (await t.changedSince(_db, since))
          .where((json) => !pulledIds.contains(json['id']))
          .toList();
      for (var i = 0; i < changed.length; i += _batchLimit) {
        final batch = _firestore.batch();
        for (final json in changed.skip(i).take(_batchLimit)) {
          batch.set(col.doc(json['id'] as String), json);
        }
        await batch.commit();
      }
      pushed += changed.length;
    }

    // Small overlap tolerates rows written while this sync was running.
    final watermark = startedAt.subtract(const Duration(minutes: 1));
    await _prefs.write(PrefKeys.lastSyncAt, '${watermark.millisecondsSinceEpoch}');
    return SyncResult(pulled: pulled, pushed: pushed, at: startedAt);
  }

  /// Forces the next sync to re-pull and re-push everything.
  Future<void> resetWatermark() => _prefs.remove(PrefKeys.lastSyncAt);
}
