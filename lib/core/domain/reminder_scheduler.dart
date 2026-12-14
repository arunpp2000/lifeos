/// Notification channels. Each maps to an Android notification channel.
enum ReminderChannel {
  tasks('lifeos_tasks', 'Task reminders', 'Reminders for tasks you scheduled'),
  medicine('lifeos_medicine', 'Medicine reminders', 'Time to take your medicine'),
  habits('lifeos_habits', 'Habit reminders', 'Nudges for your daily habits'),
  focus('lifeos_focus', 'Focus timer', 'Focus and break timer alerts'),
  summary('lifeos_summary', 'Daily review', 'Evening summary of your day');

  const ReminderChannel(this.id, this.title, this.description);

  final String id;
  final String title;
  final String description;
}

/// Domain-level abstraction over local notifications so feature use cases
/// don't depend on a plugin.
abstract interface class ReminderScheduler {
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required ReminderChannel channel,
    String? payload,
  });

  /// Repeats every day at [minuteOfDay] (minutes after midnight).
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int minuteOfDay,
    required ReminderChannel channel,
    String? payload,
  });

  /// Repeats every week on [weekday] (1 = Monday … 7 = Sunday).
  Future<void> scheduleWeekly({
    required int id,
    required String title,
    required String body,
    required int weekday,
    required int minuteOfDay,
    required ReminderChannel channel,
    String? payload,
  });

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required ReminderChannel channel,
    String? payload,
  });

  Future<void> cancel(int id);
}
