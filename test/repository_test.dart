// Repository tests against an in-memory SQLite database.
// Requires the sqlite3 shared library on the host (preinstalled on macOS;
// `sudo apt install libsqlite3-dev` on Debian/Ubuntu).
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/services/notification_service.dart';
import 'package:lifeos/features/habits/data/drift_habit_repository.dart';
import 'package:lifeos/features/habits/domain/habit.dart';
import 'package:lifeos/features/habits/domain/habit_repository.dart';
import 'package:lifeos/features/tasks/data/drift_task_repository.dart';
import 'package:lifeos/features/tasks/domain/task.dart';
import 'package:lifeos/features/tasks/domain/task_use_cases.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('seeds default task categories', () async {
    final cats = await DriftTaskRepository(db).watchCategories().first;
    expect(cats.map((c) => c.name), containsAll(['Personal', 'Work', 'Health']));
  });

  test('tasks save with subtasks, complete, and recur', () async {
    final repo = DriftTaskRepository(db);
    final useCases = TaskUseCases(repo, const NoopReminderScheduler());
    final now = DateTime.now();
    final task = Task(
      id: 'series',
      title: 'Stretch',
      dueDate: DateTime(now.year, now.month, now.day),
      recurrence: Recurrence.daily,
      createdAt: now,
      updatedAt: now,
      subtasks: const [Subtask(id: 's1', taskId: 'series', title: 'Neck')],
    );
    await useCases.save(task);

    final saved = await repo.getTask('series');
    expect(saved?.subtasks.single.title, 'Neck');

    final next = await useCases.toggleComplete(saved!);
    expect(next, isNotNull);

    final all = await repo.watchTasks().first;
    expect(all.length, 2);
    expect(all.firstWhere((t) => t.id == 'series').isCompleted, isTrue);

    // Undo + redo must not create a duplicate occurrence.
    final completed = all.firstWhere((t) => t.id == 'series');
    await useCases.toggleComplete(completed);
    await useCases.toggleComplete((await repo.getTask('series'))!);
    expect((await repo.watchTasks().first).length, 2);
  });

  test('deleting a task soft-deletes it', () async {
    final repo = DriftTaskRepository(db);
    final now = DateTime.now();
    await repo.saveTask(Task(id: 'x', title: 'Temp', createdAt: now, updatedAt: now));
    await repo.deleteTask('x');
    expect(await repo.watchTasks().first, isEmpty);
    expect(await repo.exists('x'), isFalse);
  });

  test('habit completions upsert per day', () async {
    final repo = DriftHabitRepository(db);
    final useCases = HabitUseCases(repo, const NoopReminderScheduler());
    final habit = Habit(id: 'h', name: 'Water', targetCount: 3, color: 0, createdAt: DateTime(2026, 1, 1));
    await useCases.save(habit);
    final day = DateTime(2026, 12, 14);
    await useCases.increment(habit, day);
    await useCases.increment(habit, day);
    expect(await repo.completionsOn('h', day), 2);
    await useCases.decrement(habit, day);
    await useCases.decrement(habit, day);
    expect(await repo.completionsOn('h', day), 0);
    expect(await repo.watchLogs().first, isEmpty);
  });
}
