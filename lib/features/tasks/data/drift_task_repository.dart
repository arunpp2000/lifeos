import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/task.dart';
import '../domain/task_repository.dart';

extension on TaskRow {
  Task toEntity(List<Subtask> subtasks) => Task(
        id: id,
        title: title,
        notes: notes,
        categoryId: categoryId,
        priority: TaskPriority.fromIndex(priority),
        isCompleted: isCompleted,
        completedAt: completedAt,
        dueDate: dueDate,
        startTime: startTime,
        endTime: endTime,
        recurrence: Recurrence.parse(recurrence),
        reminderAt: reminderAt,
        estimatedMinutes: estimatedMinutes,
        sortOrder: sortOrder,
        createdAt: createdAt,
        updatedAt: updatedAt,
        subtasks: subtasks,
      );
}

extension on SubtaskRow {
  Subtask toEntity() => Subtask(
        id: id,
        taskId: taskId,
        title: title,
        isCompleted: isCompleted,
        sortOrder: sortOrder,
      );
}

extension on TaskCategoryRow {
  TaskCategory toEntity() => TaskCategory(
        id: id,
        name: name,
        color: color,
        icon: icon,
        sortOrder: sortOrder,
      );
}

class DriftTaskRepository implements TaskRepository {
  DriftTaskRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Task>> watchTasks() {
    final t = _db.tasks;
    final s = _db.subtasks;
    final query = _db.select(t).join([
      leftOuterJoin(s, s.taskId.equalsExp(t.id) & s.isDeleted.equals(false)),
    ])
      ..where(t.isDeleted.equals(false))
      ..orderBy([
        OrderingTerm.asc(t.sortOrder),
        OrderingTerm.asc(t.createdAt),
        OrderingTerm.asc(s.sortOrder),
      ]);

    return query.watch().map((rows) {
      final tasks = <String, TaskRow>{};
      final subtasks = <String, List<Subtask>>{};
      for (final row in rows) {
        final task = row.readTable(t);
        tasks.putIfAbsent(task.id, () => task);
        final sub = row.readTableOrNull(s);
        if (sub != null) (subtasks[task.id] ??= <Subtask>[]).add(sub.toEntity());
      }
      return [
        for (final row in tasks.values) row.toEntity(subtasks[row.id] ?? const []),
      ];
    });
  }

  @override
  Stream<List<TaskCategory>> watchCategories() {
    return (_db.select(_db.taskCategories)
          ..where((c) => c.isDeleted.equals(false))
          ..orderBy([(c) => OrderingTerm.asc(c.sortOrder), (c) => OrderingTerm.asc(c.name)]))
        .watch()
        .map((rows) => rows.map((r) => r.toEntity()).toList());
  }

  @override
  Future<Task?> getTask(String id) async {
    final row = await (_db.select(_db.tasks)
          ..where((t) => t.id.equals(id) & t.isDeleted.equals(false)))
        .getSingleOrNull();
    if (row == null) return null;
    final subs = await (_db.select(_db.subtasks)
          ..where((s) => s.taskId.equals(id) & s.isDeleted.equals(false))
          ..orderBy([(s) => OrderingTerm.asc(s.sortOrder)]))
        .get();
    return row.toEntity(subs.map((s) => s.toEntity()).toList());
  }

  @override
  Future<bool> exists(String id) async {
    final row = await (_db.select(_db.tasks)..where((t) => t.id.equals(id))).getSingleOrNull();
    return row != null && !row.isDeleted;
  }

  @override
  Future<void> saveTask(Task task) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await _db.into(_db.tasks).insertOnConflictUpdate(
            TasksCompanion(
              id: Value(task.id),
              title: Value(task.title),
              notes: Value(task.notes),
              categoryId: Value(task.categoryId),
              priority: Value(task.priority.index),
              isCompleted: Value(task.isCompleted),
              completedAt: Value(task.completedAt),
              dueDate: Value(task.dueDate),
              startTime: Value(task.startTime),
              endTime: Value(task.endTime),
              recurrence: Value(task.recurrence.name),
              reminderAt: Value(task.reminderAt),
              estimatedMinutes: Value(task.estimatedMinutes),
              sortOrder: Value(task.sortOrder),
              createdAt: Value(task.createdAt),
              updatedAt: Value(now),
              isDeleted: const Value(false),
            ),
          );

      final keep = task.subtasks.map((s) => s.id).toList();
      await (_db.update(_db.subtasks)
            ..where((s) =>
                s.taskId.equals(task.id) & s.isDeleted.equals(false) & s.id.isNotIn(keep)))
          .write(SubtasksCompanion(isDeleted: const Value(true), updatedAt: Value(now)));

      for (var i = 0; i < task.subtasks.length; i++) {
        final sub = task.subtasks[i];
        await _db.into(_db.subtasks).insertOnConflictUpdate(
              SubtasksCompanion(
                id: Value(sub.id),
                taskId: Value(task.id),
                title: Value(sub.title),
                isCompleted: Value(sub.isCompleted),
                sortOrder: Value(i),
                createdAt: Value(now),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });
  }

  @override
  Future<void> setCompleted(String id, {required bool completed, DateTime? at}) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        isCompleted: Value(completed),
        completedAt: Value(completed ? (at ?? DateTime.now()) : null),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> deleteTask(String id) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await (_db.update(_db.tasks)..where((t) => t.id.equals(id)))
          .write(TasksCompanion(isDeleted: const Value(true), updatedAt: Value(now)));
      await (_db.update(_db.subtasks)..where((s) => s.taskId.equals(id)))
          .write(SubtasksCompanion(isDeleted: const Value(true), updatedAt: Value(now)));
    });
  }

  @override
  Future<void> setSubtaskCompleted(String id, bool completed) async {
    await (_db.update(_db.subtasks)..where((s) => s.id.equals(id))).write(
      SubtasksCompanion(isCompleted: Value(completed), updatedAt: Value(DateTime.now())),
    );
  }

  @override
  Future<void> saveCategory(TaskCategory category) async {
    final now = DateTime.now();
    await _db.into(_db.taskCategories).insertOnConflictUpdate(
          TaskCategoriesCompanion(
            id: Value(category.id),
            name: Value(category.name),
            color: Value(category.color),
            icon: Value(category.icon),
            sortOrder: Value(category.sortOrder),
            createdAt: Value(now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
  }

  @override
  Future<void> deleteCategory(String id) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await (_db.update(_db.taskCategories)..where((c) => c.id.equals(id)))
          .write(TaskCategoriesCompanion(isDeleted: const Value(true), updatedAt: Value(now)));
      await (_db.update(_db.tasks)..where((t) => t.categoryId.equals(id)))
          .write(TasksCompanion(categoryId: const Value(null), updatedAt: Value(now)));
    });
  }
}
