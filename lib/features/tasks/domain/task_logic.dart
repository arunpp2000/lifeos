import '../../../core/utils/date_utils.dart';
import 'task.dart';

/// Computes the next occurrence of a recurring task.
abstract final class RecurrenceCalculator {
  static DateTime nextDate(DateTime from, Recurrence r) {
    final d = Dates.dateOnly(from);
    switch (r) {
      case Recurrence.none:
        return d;
      case Recurrence.daily:
        return Dates.addDays(d, 1);
      case Recurrence.weekdays:
        var next = Dates.addDays(d, 1);
        while (next.weekday == DateTime.saturday || next.weekday == DateTime.sunday) {
          next = Dates.addDays(next, 1);
        }
        return next;
      case Recurrence.weekly:
        return Dates.addDays(d, 7);
      case Recurrence.monthly:
        final y = d.month == 12 ? d.year + 1 : d.year;
        final m = d.month == 12 ? 1 : d.month + 1;
        final day = d.day.clamp(1, Dates.daysInMonth(y, m)).toInt();
        return DateTime(y, m, day);
    }
  }

  /// Series id shared by all occurrences: ids look like `<series>#<yyyymmdd>`.
  static String seriesId(String taskId) => taskId.split('#').first;

  /// Builds the next instance of [task] (incomplete, dates shifted, subtasks reset).
  static Task nextInstance(Task task, {required String Function() newId, DateTime? now}) {
    final base = task.plannedDay ?? Dates.dateOnly(now ?? DateTime.now());
    final nextDue = nextDate(base, task.recurrence);
    final shift = Dates.daysBetween(base, nextDue);
    DateTime? move(DateTime? t) => t == null ? null : Dates.addDays(t, shift);
    final id = '${seriesId(task.id)}#${Dates.dayKey(nextDue)}';
    final created = now ?? DateTime.now();
    return task.copyWith(
      id: id,
      isCompleted: false,
      completedAt: null,
      dueDate: nextDue,
      startTime: move(task.startTime),
      endTime: move(task.endTime),
      reminderAt: move(task.reminderAt),
      createdAt: created,
      updatedAt: created,
      subtasks: [
        for (final s in task.subtasks)
          s.copyWith(id: newId(), taskId: id, isCompleted: false),
      ],
    );
  }
}

/// Pure filtering / sorting helpers used by several screens.
abstract final class TaskQueries {
  static int compareForDisplay(Task a, Task b) {
    if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
    final at = a.startTime, bt = b.startTime;
    if (at != null && bt != null) {
      final c = Dates.minuteOfDay(at).compareTo(Dates.minuteOfDay(bt));
      if (c != 0) return c;
    } else if (at != null) {
      return -1;
    } else if (bt != null) {
      return 1;
    }
    final p = b.priority.index.compareTo(a.priority.index);
    if (p != 0) return p;
    final s = a.sortOrder.compareTo(b.sortOrder);
    if (s != 0) return s;
    return a.createdAt.compareTo(b.createdAt);
  }

  static List<Task> sorted(Iterable<Task> tasks) => tasks.toList()..sort(compareForDisplay);

  /// Tasks planned for [day]; when [day] is today, overdue tasks are included.
  static List<Task> forDay(List<Task> tasks, DateTime day, {DateTime? today}) {
    final isToday = Dates.isSameDay(day, today ?? DateTime.now());
    return sorted(tasks.where((t) =>
        t.isRelevantOn(day) || (isToday && t.isOverdueOn(day))));
  }

  static List<Task> overdue(List<Task> tasks, DateTime today) =>
      sorted(tasks.where((t) => t.isOverdueOn(today)));

  static List<Task> upcoming(List<Task> tasks, DateTime today, {int days = 14}) {
    final start = Dates.addDays(Dates.dateOnly(today), 1);
    final end = Dates.addDays(start, days);
    final list = tasks.where((t) {
      final d = t.plannedDay;
      return !t.isCompleted && d != null && !d.isBefore(start) && d.isBefore(end);
    }).toList()
      ..sort((a, b) {
        final c = a.plannedDay!.compareTo(b.plannedDay!);
        return c != 0 ? c : compareForDisplay(a, b);
      });
    return list;
  }

  static List<Task> inbox(List<Task> tasks) =>
      sorted(tasks.where((t) => !t.isCompleted && t.plannedDay == null));

  static List<Task> completed(List<Task> tasks) => tasks.where((t) => t.isCompleted).toList()
    ..sort((a, b) => (b.completedAt ?? b.updatedAt).compareTo(a.completedAt ?? a.updatedAt));

  static List<Task> search(List<Task> tasks, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return tasks;
    return tasks
        .where((t) =>
            t.title.toLowerCase().contains(q) ||
            (t.notes?.toLowerCase().contains(q) ?? false) ||
            t.subtasks.any((s) => s.title.toLowerCase().contains(q)))
        .toList();
  }

  /// (done, total) of tasks relevant to [day].
  static (int, int) completionOn(List<Task> tasks, DateTime day) {
    var done = 0, total = 0;
    for (final t in tasks) {
      if (t.isRelevantOn(day)) {
        total++;
        if (t.isCompleted) done++;
      }
    }
    return (done, total);
  }
}
