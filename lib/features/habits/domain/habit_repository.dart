import '../../../core/domain/reminder_scheduler.dart';
import '../../../core/utils/ids.dart';
import 'habit.dart';

abstract interface class HabitRepository {
  Stream<List<Habit>> watchHabits({bool includeArchived = false});

  /// Every non-deleted log (small: one row per habit per day).
  Stream<List<HabitLog>> watchLogs();

  Future<Habit?> getHabit(String id);

  Future<void> saveHabit(Habit habit);

  Future<void> deleteHabit(String id);

  Future<int> completionsOn(String habitId, DateTime day);

  Future<void> setCompletions(String habitId, DateTime day, int completions);
}

class HabitUseCases {
  HabitUseCases(this._repo, this._reminders);

  final HabitRepository _repo;
  final ReminderScheduler _reminders;

  static int _dailyId(String habitId) => Ids.notificationId('habit:$habitId');
  static int _weeklyId(String habitId, int weekday) => Ids.notificationId('habit:$habitId:$weekday');

  Future<void> save(Habit habit) async {
    await _repo.saveHabit(habit);
    await _syncReminders(habit);
  }

  Future<void> delete(Habit habit) async {
    await _repo.deleteHabit(habit.id);
    await _cancelReminders(habit.id);
  }

  Future<void> setArchived(Habit habit, bool archived) async {
    final updated = Habit(
      id: habit.id,
      name: habit.name,
      description: habit.description,
      kind: habit.kind,
      weekdays: habit.weekdays,
      targetCount: habit.targetCount,
      unit: habit.unit,
      color: habit.color,
      icon: habit.icon,
      reminderMinutes: habit.reminderMinutes,
      archived: archived,
      sortOrder: habit.sortOrder,
      createdAt: habit.createdAt,
    );
    await save(updated);
  }

  /// Adds one completion (good habit) or one slip (bad habit).
  Future<void> increment(Habit habit, DateTime day) async {
    final current = await _repo.completionsOn(habit.id, day);
    final cap = habit.kind == HabitKind.good ? habit.targetCount * 10 : 999;
    if (current >= cap) return;
    await _repo.setCompletions(habit.id, day, current + 1);
  }

  Future<void> decrement(Habit habit, DateTime day) async {
    final current = await _repo.completionsOn(habit.id, day);
    if (current <= 0) return;
    await _repo.setCompletions(habit.id, day, current - 1);
  }

  /// Marks a good habit fully done for [day], or clears it if already done.
  Future<void> toggleDone(Habit habit, DateTime day) async {
    final current = await _repo.completionsOn(habit.id, day);
    final next = current >= habit.targetCount ? 0 : habit.targetCount;
    await _repo.setCompletions(habit.id, day, next);
  }

  Future<void> _cancelReminders(String habitId) async {
    await _reminders.cancel(_dailyId(habitId));
    for (var d = 1; d <= 7; d++) {
      await _reminders.cancel(_weeklyId(habitId, d));
    }
  }

  Future<void> _syncReminders(Habit habit) async {
    await _cancelReminders(habit.id);
    final minutes = habit.reminderMinutes;
    if (minutes == null || habit.archived) return;
    final body = habit.kind == HabitKind.good
        ? (habit.targetCount > 1
            ? 'Goal: ${habit.targetCount}${habit.unit == null ? '' : ' ${habit.unit}'} today'
            : 'Keep your streak going')
        : 'Stay strong — you can do this';
    if (habit.kind == HabitKind.bad || habit.isEveryDay) {
      await _reminders.scheduleDaily(
        id: _dailyId(habit.id),
        title: habit.name,
        body: body,
        minuteOfDay: minutes,
        channel: ReminderChannel.habits,
        payload: '/habits',
      );
      return;
    }
    for (var d = 1; d <= 7; d++) {
      if (!habit.isScheduledOnWeekday(d)) continue;
      await _reminders.scheduleWeekly(
        id: _weeklyId(habit.id, d),
        title: habit.name,
        body: body,
        weekday: d,
        minuteOfDay: minutes,
        channel: ReminderChannel.habits,
        payload: '/habits',
      );
    }
  }
}
