import '../../../core/domain/reminder_scheduler.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/ids.dart';
import 'task.dart';
import 'task_logic.dart';
import 'task_repository.dart';

/// Application logic for tasks: persistence + reminders + recurrence.
class TaskUseCases {
  TaskUseCases(this._repo, this._reminders);

  final TaskRepository _repo;
  final ReminderScheduler _reminders;

  static int notificationIdFor(String taskId) => Ids.notificationId('task:$taskId');

  Future<void> save(Task task) async {
    final now = DateTime.now();
    await _repo.saveTask(task.copyWith(updatedAt: now));
    await _syncReminder(task);
  }

  /// Toggles completion. Completing a recurring task creates its next instance.
  /// Returns the next instance when one was created.
  Future<Task?> toggleComplete(Task task) async {
    if (task.isCompleted) {
      await _repo.setCompleted(task.id, completed: false);
      await _syncReminder(task.copyWith(isCompleted: false, completedAt: null));
      return null;
    }
    final now = DateTime.now();
    await _repo.setCompleted(task.id, completed: true, at: now);
    await _reminders.cancel(notificationIdFor(task.id));

    if (!task.isRecurring) return null;
    final next = RecurrenceCalculator.nextInstance(task, newId: Ids.newId, now: now);
    // Re-completing after an undo must not spawn duplicates.
    if (await _repo.exists(next.id)) return null;
    await _repo.saveTask(next);
    await _syncReminder(next);
    return next;
  }

  Future<void> delete(Task task) async {
    await _repo.deleteTask(task.id);
    await _reminders.cancel(notificationIdFor(task.id));
  }

  /// Restores a soft-deleted task (used by "Undo").
  Future<void> restore(Task task) => save(task);

  Future<void> toggleSubtask(Subtask subtask) =>
      _repo.setSubtaskCompleted(subtask.id, !subtask.isCompleted);

  Future<void> _syncReminder(Task task) async {
    final id = notificationIdFor(task.id);
    await _reminders.cancel(id);
    final at = task.reminderAt;
    if (task.isCompleted || at == null || !at.isAfter(DateTime.now())) return;
    final when = task.startTime == null ? 'Reminder' : 'Starts at ${Fmt.time(task.startTime!)}';
    await _reminders.scheduleOnce(
      id: id,
      title: task.title,
      body: task.notes?.isNotEmpty == true ? '$when · ${task.notes}' : when,
      when: at,
      channel: ReminderChannel.tasks,
      payload: '/task-editor?id=${Uri.encodeComponent(task.id)}',
    );
  }
}
