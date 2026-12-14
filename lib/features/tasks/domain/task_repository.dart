import 'task.dart';

abstract interface class TaskRepository {
  /// All non-deleted tasks with their subtasks.
  Stream<List<Task>> watchTasks();

  Stream<List<TaskCategory>> watchCategories();

  Future<Task?> getTask(String id);

  Future<bool> exists(String id);

  /// Upserts the task and replaces its subtasks with [Task.subtasks].
  Future<void> saveTask(Task task);

  Future<void> setCompleted(String id, {required bool completed, DateTime? at});

  Future<void> deleteTask(String id);

  Future<void> setSubtaskCompleted(String id, bool completed);

  Future<void> saveCategory(TaskCategory category);

  Future<void> deleteCategory(String id);
}
