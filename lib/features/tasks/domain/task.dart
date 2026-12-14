import '../../../core/utils/date_utils.dart';

enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High'),
  urgent('Urgent');

  const TaskPriority(this.label);
  final String label;

  static TaskPriority fromIndex(int i) => values[i.clamp(0, values.length - 1).toInt()];
}

enum Recurrence {
  none('Does not repeat'),
  daily('Every day'),
  weekdays('Weekdays'),
  weekly('Every week'),
  monthly('Every month');

  const Recurrence(this.label);
  final String label;

  static Recurrence parse(String? raw) =>
      values.firstWhere((r) => r.name == raw, orElse: () => Recurrence.none);
}

class TaskCategory {
  const TaskCategory({
    required this.id,
    required this.name,
    required this.color,
    required this.icon,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final int color;
  final String icon;
  final int sortOrder;
}

class Subtask {
  const Subtask({
    required this.id,
    required this.taskId,
    required this.title,
    this.isCompleted = false,
    this.sortOrder = 0,
  });

  final String id;
  final String taskId;
  final String title;
  final bool isCompleted;
  final int sortOrder;

  Subtask copyWith({String? id, String? taskId, String? title, bool? isCompleted, int? sortOrder}) =>
      Subtask(
        id: id ?? this.id,
        taskId: taskId ?? this.taskId,
        title: title ?? this.title,
        isCompleted: isCompleted ?? this.isCompleted,
        sortOrder: sortOrder ?? this.sortOrder,
      );
}

const _unset = Object();

class Task {
  const Task({
    required this.id,
    required this.title,
    this.notes,
    this.categoryId,
    this.priority = TaskPriority.medium,
    this.isCompleted = false,
    this.completedAt,
    this.dueDate,
    this.startTime,
    this.endTime,
    this.recurrence = Recurrence.none,
    this.reminderAt,
    this.estimatedMinutes,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
    this.subtasks = const [],
  });

  final String id;
  final String title;
  final String? notes;
  final String? categoryId;
  final TaskPriority priority;
  final bool isCompleted;
  final DateTime? completedAt;

  /// Calendar day the task is due (time component ignored).
  final DateTime? dueDate;
  final DateTime? startTime;
  final DateTime? endTime;
  final Recurrence recurrence;
  final DateTime? reminderAt;
  final int? estimatedMinutes;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<Subtask> subtasks;

  int get completedSubtaskCount => subtasks.where((s) => s.isCompleted).length;

  bool get hasSubtasks => subtasks.isNotEmpty;

  bool get isRecurring => recurrence != Recurrence.none;

  /// The day this task "belongs" to for planning purposes.
  DateTime? get plannedDay => dueDate ?? (startTime == null ? null : Dates.dateOnly(startTime!));

  bool isDueOn(DateTime day) => Dates.isSameDay(plannedDay, day);

  bool isOverdueOn(DateTime today) {
    final d = plannedDay;
    return !isCompleted && d != null && d.isBefore(Dates.dateOnly(today));
  }

  /// Counts toward a day's completion: due that day, or completed that day.
  bool isRelevantOn(DateTime day) =>
      isDueOn(day) || (isCompleted && Dates.isSameDay(completedAt, day));

  bool isDoneOn(DateTime day) => isCompleted && isRelevantOn(day);

  Task copyWith({
    String? id,
    String? title,
    Object? notes = _unset,
    Object? categoryId = _unset,
    TaskPriority? priority,
    bool? isCompleted,
    Object? completedAt = _unset,
    Object? dueDate = _unset,
    Object? startTime = _unset,
    Object? endTime = _unset,
    Recurrence? recurrence,
    Object? reminderAt = _unset,
    Object? estimatedMinutes = _unset,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<Subtask>? subtasks,
  }) {
    T? pick<T>(Object? value, T? current) => identical(value, _unset) ? current : value as T?;
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: pick<String>(notes, this.notes),
      categoryId: pick<String>(categoryId, this.categoryId),
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: pick<DateTime>(completedAt, this.completedAt),
      dueDate: pick<DateTime>(dueDate, this.dueDate),
      startTime: pick<DateTime>(startTime, this.startTime),
      endTime: pick<DateTime>(endTime, this.endTime),
      recurrence: recurrence ?? this.recurrence,
      reminderAt: pick<DateTime>(reminderAt, this.reminderAt),
      estimatedMinutes: pick<int>(estimatedMinutes, this.estimatedMinutes),
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      subtasks: subtasks ?? this.subtasks,
    );
  }
}
