import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/focus_session.dart';

extension on FocusSessionRow {
  FocusSession toEntity() => FocusSession(
        id: id,
        taskId: taskId,
        label: label,
        mode: FocusMode.parse(mode),
        plannedMinutes: plannedMinutes,
        actualSeconds: actualSeconds,
        startedAt: startedAt,
        endedAt: endedAt,
        completed: completed,
        interruptions: interruptions,
      );
}

class DriftFocusRepository implements FocusRepository {
  DriftFocusRepository(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$FocusSessionsTable, FocusSessionRow> _between(DateTime start, DateTime end) {
    return _db.select(_db.focusSessions)
      ..where((f) =>
          f.isDeleted.equals(false) &
          f.startedAt.isBiggerOrEqualValue(start) &
          f.startedAt.isSmallerThanValue(end))
      ..orderBy([(f) => OrderingTerm.desc(f.startedAt)]);
  }

  @override
  Stream<List<FocusSession>> watchBetween(DateTime start, DateTime end) =>
      _between(start, end).watch().map((rows) => rows.map((r) => r.toEntity()).toList());

  @override
  Future<List<FocusSession>> getBetween(DateTime start, DateTime end) async =>
      (await _between(start, end).get()).map((r) => r.toEntity()).toList();

  @override
  Future<void> save(FocusSession s) async {
    final now = DateTime.now();
    await _db.into(_db.focusSessions).insertOnConflictUpdate(
          FocusSessionsCompanion(
            id: Value(s.id),
            taskId: Value(s.taskId),
            label: Value(s.label),
            mode: Value(s.mode.name),
            plannedMinutes: Value(s.plannedMinutes),
            actualSeconds: Value(s.actualSeconds),
            startedAt: Value(s.startedAt),
            endedAt: Value(s.endedAt),
            completed: Value(s.completed),
            interruptions: Value(s.interruptions),
            createdAt: Value(now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
  }

  @override
  Future<void> delete(String id) async {
    await (_db.update(_db.focusSessions)..where((f) => f.id.equals(id))).write(
      FocusSessionsCompanion(isDeleted: const Value(true), updatedAt: Value(DateTime.now())),
    );
  }
}
