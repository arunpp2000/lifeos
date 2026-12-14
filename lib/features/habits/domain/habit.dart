import 'dart:math' as math;

import '../../../core/utils/date_utils.dart';

enum HabitKind {
  good('Build', 'A habit you want to do'),
  bad('Break', 'A habit you want to quit');

  const HabitKind(this.label, this.description);
  final String label;
  final String description;

  static HabitKind parse(String? raw) => raw == 'bad' ? HabitKind.bad : HabitKind.good;
}

class Habit {
  const Habit({
    required this.id,
    required this.name,
    this.description,
    this.kind = HabitKind.good,
    this.weekdays = everyDayMask,
    this.targetCount = 1,
    this.unit,
    required this.color,
    this.icon = 'star',
    this.reminderMinutes,
    this.archived = false,
    this.sortOrder = 0,
    required this.createdAt,
  });

  static const everyDayMask = 127;

  final String id;
  final String name;
  final String? description;
  final HabitKind kind;

  /// Bit 0 = Monday … bit 6 = Sunday.
  final int weekdays;
  final int targetCount;
  final String? unit;
  final int color;
  final String icon;
  final int? reminderMinutes;
  final bool archived;
  final int sortOrder;
  final DateTime createdAt;

  bool get isEveryDay => weekdays == everyDayMask;

  bool isScheduledOnWeekday(int weekday) => (weekdays & (1 << (weekday - 1))) != 0;

  /// Bad habits are tracked every day.
  bool isScheduledOn(DateTime day) => kind == HabitKind.bad || isScheduledOnWeekday(day.weekday);

  bool isDoneWith(int completions) =>
      kind == HabitKind.good ? completions >= targetCount : completions == 0;

  String get scheduleLabel {
    if (kind == HabitKind.bad || isEveryDay) return 'Every day';
    if (weekdays == 31) return 'Weekdays';
    if (weekdays == 96) return 'Weekends';
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return [for (var i = 0; i < 7; i++) if (isScheduledOnWeekday(i + 1)) names[i]].join(', ');
  }
}

class HabitLog {
  const HabitLog({
    required this.id,
    required this.habitId,
    required this.day,
    required this.completions,
    this.note,
  });

  final String id;
  final String habitId;
  final DateTime day;
  final int completions;
  final String? note;
}

class HabitStats {
  const HabitStats({
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.completionRate = 0,
    this.totalCompletions = 0,
  });

  final int currentStreak;
  final int bestStreak;

  /// Share of scheduled days done over the last 30 days (0–1).
  final double completionRate;
  final int totalCompletions;
}

/// A habit together with its state on a specific day.
class HabitDayStatus {
  const HabitDayStatus({
    required this.habit,
    required this.completions,
    required this.stats,
    required this.recent,
  });

  final Habit habit;
  final int completions;
  final HabitStats stats;

  /// Completions for the last 7 days, oldest first (today last).
  final List<int> recent;

  bool get isDone => habit.isDoneWith(completions);

  double get progress => habit.kind == HabitKind.bad
      ? (completions == 0 ? 1.0 : 0.0)
      : (habit.targetCount == 0 ? 0 : (completions / habit.targetCount).clamp(0.0, 1.0).toDouble());
}

abstract final class HabitCalculator {
  static String logId(String habitId, DateTime day) => '${habitId}_${Dates.dayKey(day)}';

  /// [byDay] maps [Dates.dayKey] → completions.
  static HabitStats stats(Habit habit, Map<String, int> byDay, DateTime today) {
    final start = Dates.dateOnly(habit.createdAt);
    final end = Dates.dateOnly(today);
    final total = byDay.values.fold<int>(0, (a, b) => a + b);
    if (end.isBefore(start)) return HabitStats(totalCompletions: total);

    int countOn(DateTime d) => byDay[Dates.dayKey(d)] ?? 0;
    final days = Dates.daysBetween(start, end);
    final windowStart = Dates.addDays(end, -29);

    var run = 0;
    var best = 0;
    var windowScheduled = 0;
    var windowDone = 0;

    for (var i = 0; i <= days; i++) {
      final d = Dates.addDays(start, i);
      final isToday = i == days;
      if (!habit.isScheduledOn(d)) continue;
      final done = habit.isDoneWith(countOn(d));

      if (done) {
        run++;
        best = math.max(best, run);
      } else if (!isToday || habit.kind == HabitKind.bad) {
        // A good habit not yet done today doesn't break the streak.
        run = 0;
      }

      if (!d.isBefore(windowStart)) {
        if (isToday && !done && habit.kind == HabitKind.good) continue;
        windowScheduled++;
        if (done) windowDone++;
      }
    }

    return HabitStats(
      currentStreak: run,
      bestStreak: best,
      completionRate: windowScheduled == 0 ? 0 : windowDone / windowScheduled,
      totalCompletions: total,
    );
  }

  static List<int> recent(Map<String, int> byDay, DateTime today, {int days = 7}) => [
        for (var i = days - 1; i >= 0; i--) byDay[Dates.dayKey(Dates.addDays(today, -i))] ?? 0,
      ];

  /// (done, scheduled) across habits for [day].
  static (int, int) completionOn(
    List<Habit> habits,
    Map<String, Map<String, int>> logsByHabit,
    DateTime day,
  ) {
    var done = 0, total = 0;
    final key = Dates.dayKey(day);
    for (final h in habits) {
      if (h.archived || !h.isScheduledOn(day)) continue;
      if (Dates.dateOnly(h.createdAt).isAfter(Dates.dateOnly(day))) continue;
      total++;
      if (h.isDoneWith(logsByHabit[h.id]?[key] ?? 0)) done++;
    }
    return (done, total);
  }
}
