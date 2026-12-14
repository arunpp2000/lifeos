import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/date_utils.dart';
import '../domain/habit.dart';
import '../domain/habit_repository.dart';

extension on HabitRow {
  Habit toEntity() => Habit(
        id: id,
        name: name,
        description: description,
        kind: HabitKind.parse(kind),
        weekdays: weekdays,
        targetCount: targetCount,
        unit: unit,
        color: color,
        icon: icon,
        reminderMinutes: reminderMinutes,
        archived: archived,
        sortOrder: sortOrder,
        createdAt: createdAt,
      );
}

extension on HabitLogRow {
  HabitLog toEntity() => HabitLog(
        id: id,
        habitId: habitId,
        day: day,
        completions: completions,
        note: note,
      );
}

class DriftHabitRepository implements HabitRepository {
  DriftHabitRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Habit>> watchHabits({bool includeArchived = false}) {
    final q = _db.select(_db.habits)
      ..where((h) => includeArchived
          ? h.isDeleted.equals(false)
          : h.isDeleted.equals(false) & h.archived.equals(false))
      ..orderBy([(h) => OrderingTerm.asc(h.sortOrder), (h) => OrderingTerm.asc(h.createdAt)]);
    return q.watch().map((rows) => rows.map((r) => r.toEntity()).toList());
  }

  @override
  Stream<List<HabitLog>> watchLogs() {
    return (_db.select(_db.habitLogs)..where((l) => l.isDeleted.equals(false)))
        .watch()
        .map((rows) => rows.map((r) => r.toEntity()).toList());
  }

  @override
  Future<Habit?> getHabit(String id) async {
    final row = await (_db.select(_db.habits)..where((h) => h.id.equals(id))).getSingleOrNull();
    return row == null || row.isDeleted ? null : row.toEntity();
  }

  @override
  Future<void> saveHabit(Habit h) async {
    final now = DateTime.now();
    await _db.into(_db.habits).insertOnConflictUpdate(
          HabitsCompanion(
            id: Value(h.id),
            name: Value(h.name),
            description: Value(h.description),
            kind: Value(h.kind.name),
            weekdays: Value(h.weekdays),
            targetCount: Value(h.targetCount),
            unit: Value(h.unit),
            color: Value(h.color),
            icon: Value(h.icon),
            reminderMinutes: Value(h.reminderMinutes),
            archived: Value(h.archived),
            sortOrder: Value(h.sortOrder),
            createdAt: Value(h.createdAt),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
  }

  @override
  Future<void> deleteHabit(String id) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await (_db.update(_db.habits)..where((h) => h.id.equals(id)))
          .write(HabitsCompanion(isDeleted: const Value(true), updatedAt: Value(now)));
      await (_db.update(_db.habitLogs)..where((l) => l.habitId.equals(id)))
          .write(HabitLogsCompanion(isDeleted: const Value(true), updatedAt: Value(now)));
    });
  }

  @override
  Future<int> completionsOn(String habitId, DateTime day) async {
    final row = await (_db.select(_db.habitLogs)
          ..where((l) => l.id.equals(HabitCalculator.logId(habitId, day))))
        .getSingleOrNull();
    if (row == null || row.isDeleted) return 0;
    return row.completions;
  }

  @override
  Future<void> setCompletions(String habitId, DateTime day, int completions) async {
    final now = DateTime.now();
    final d = Dates.dateOnly(day);
    await _db.into(_db.habitLogs).insertOnConflictUpdate(
          HabitLogsCompanion(
            id: Value(HabitCalculator.logId(habitId, d)),
            habitId: Value(habitId),
            day: Value(d),
            completions: Value(completions),
            createdAt: Value(now),
            updatedAt: Value(now),
            isDeleted: Value(completions <= 0),
          ),
        );
  }
}
