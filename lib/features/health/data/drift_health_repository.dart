import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/ids.dart';
import '../domain/health.dart';

class DriftHealthRepository implements HealthRepository {
  DriftHealthRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<WaterLog>> watchWater(DateTime start, DateTime end) {
    return (_db.select(_db.waterLogs)
          ..where((w) =>
              w.isDeleted.equals(false) &
              w.loggedAt.isBiggerOrEqualValue(start) &
              w.loggedAt.isSmallerThanValue(end))
          ..orderBy([(w) => OrderingTerm.desc(w.loggedAt)]))
        .watch()
        .map((rows) => [
              for (final r in rows) WaterLog(id: r.id, amountMl: r.amountMl, loggedAt: r.loggedAt),
            ]);
  }

  @override
  Stream<List<Workout>> watchWorkouts(DateTime start, DateTime end) {
    return (_db.select(_db.workouts)
          ..where((w) =>
              w.isDeleted.equals(false) &
              w.performedAt.isBiggerOrEqualValue(start) &
              w.performedAt.isSmallerThanValue(end))
          ..orderBy([(w) => OrderingTerm.desc(w.performedAt)]))
        .watch()
        .map((rows) => [
              for (final r in rows)
                Workout(
                  id: r.id,
                  type: WorkoutType.parse(r.type),
                  durationMinutes: r.durationMinutes,
                  calories: r.calories,
                  notes: r.notes,
                  performedAt: r.performedAt,
                ),
            ]);
  }

  @override
  Future<void> addWater(int amountMl, {DateTime? at}) async {
    final now = DateTime.now();
    await _db.into(_db.waterLogs).insert(
          WaterLogsCompanion(
            id: Value(Ids.newId()),
            amountMl: Value(amountMl),
            loggedAt: Value(at ?? now),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  @override
  Future<void> deleteWater(String id) async {
    await (_db.update(_db.waterLogs)..where((w) => w.id.equals(id)))
        .write(WaterLogsCompanion(isDeleted: const Value(true), updatedAt: Value(DateTime.now())));
  }

  @override
  Future<void> saveWorkout(Workout w) async {
    final now = DateTime.now();
    await _db.into(_db.workouts).insertOnConflictUpdate(
          WorkoutsCompanion(
            id: Value(w.id),
            type: Value(w.type.name),
            durationMinutes: Value(w.durationMinutes),
            calories: Value(w.calories),
            notes: Value(w.notes),
            performedAt: Value(w.performedAt),
            createdAt: Value(now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
  }

  @override
  Future<void> deleteWorkout(String id) async {
    await (_db.update(_db.workouts)..where((w) => w.id.equals(id)))
        .write(WorkoutsCompanion(isDeleted: const Value(true), updatedAt: Value(DateTime.now())));
  }
}
