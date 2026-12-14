import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/states.dart';
import '../data/drift_task_repository.dart';
import '../domain/task.dart';
import '../domain/task_logic.dart';
import '../domain/task_repository.dart';
import '../domain/task_use_cases.dart';

final taskRepositoryProvider = Provider<TaskRepository>(
  (ref) => DriftTaskRepository(ref.watch(databaseProvider)),
);

final taskUseCasesProvider = Provider<TaskUseCases>(
  (ref) => TaskUseCases(ref.watch(taskRepositoryProvider), ref.watch(reminderSchedulerProvider)),
);

final tasksProvider = StreamProvider<List<Task>>(
  (ref) => ref.watch(taskRepositoryProvider).watchTasks(),
);

final taskCategoriesProvider = StreamProvider<List<TaskCategory>>(
  (ref) => ref.watch(taskRepositoryProvider).watchCategories(),
);

final categoryMapProvider = Provider<Map<String, TaskCategory>>((ref) {
  final cats = ref.watch(taskCategoriesProvider).dataOrNull ?? const <TaskCategory>[];
  return {for (final c in cats) c.id: c};
});

/// Tasks for today, including overdue ones.
final todayTasksProvider = Provider<AsyncValue<List<Task>>>((ref) {
  final today = ref.watch(currentDayProvider);
  return ref
      .watch(tasksProvider)
      .whenData((tasks) => TaskQueries.forDay(tasks, today, today: today));
});

/// (done, total) for today.
final todayTaskCompletionProvider = Provider<(int, int)>((ref) {
  final today = ref.watch(currentDayProvider);
  final tasks = ref.watch(tasksProvider).dataOrNull ?? const <Task>[];
  return TaskQueries.completionOn(tasks, today);
});

final taskByIdProvider = Provider.family<Task?, String>((ref, id) {
  final tasks = ref.watch(tasksProvider).dataOrNull ?? const <Task>[];
  for (final t in tasks) {
    if (t.id == id) return t;
  }
  return null;
});
