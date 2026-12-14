import 'dart:math' as math;

import '../../../core/utils/date_utils.dart';
import '../../finance/domain/finance.dart';
import '../../focus/domain/focus_session.dart';
import '../../habits/domain/habit.dart';
import '../../health/domain/health.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_logic.dart';

/// Everything measured for a single day.
class DayMetrics {
  const DayMetrics({
    required this.day,
    required this.tasksDone,
    required this.tasksTotal,
    required this.focusMinutes,
    required this.habitsDone,
    required this.habitsTotal,
    required this.waterMl,
    required this.workoutMinutes,
    required this.spentMinor,
    required this.score,
  });

  final DateTime day;
  final int tasksDone;
  final int tasksTotal;
  final int focusMinutes;
  final int habitsDone;
  final int habitsTotal;
  final int waterMl;
  final int workoutMinutes;
  final int spentMinor;

  /// Productivity score 0–100.
  final int score;
}

abstract final class ProductivityCalculator {
  static const taskWeight = 0.4;
  static const focusWeight = 0.3;
  static const habitWeight = 0.3;

  /// Weighted blend of task completion, focus vs goal and habit completion.
  /// Components with nothing scheduled are left out rather than counted as 0.
  static int score({
    required int tasksDone,
    required int tasksTotal,
    required int focusMinutes,
    required int focusGoalMinutes,
    required int habitsDone,
    required int habitsTotal,
  }) {
    var weighted = 0.0;
    var weights = 0.0;
    if (tasksTotal > 0) {
      weighted += taskWeight * (tasksDone / tasksTotal);
      weights += taskWeight;
    }
    if (focusGoalMinutes > 0) {
      weighted += focusWeight * math.min(1.0, focusMinutes / focusGoalMinutes);
      weights += focusWeight;
    }
    if (habitsTotal > 0) {
      weighted += habitWeight * (habitsDone / habitsTotal);
      weights += habitWeight;
    }
    if (weights == 0) return 0;
    return (weighted / weights * 100).round().clamp(0, 100).toInt();
  }

  static String label(int score) {
    if (score >= 85) return 'Outstanding';
    if (score >= 70) return 'Great';
    if (score >= 50) return 'Solid';
    if (score >= 25) return 'Warming up';
    return 'Just getting started';
  }
}

class StreakEntry {
  const StreakEntry(this.habit, this.streak);

  final Habit habit;
  final int streak;
}

class InsightsData {
  const InsightsData({
    required this.range,
    required this.days,
    required this.spending,
    required this.topStreaks,
  });

  final DateRange range;
  final List<DayMetrics> days;
  final FinanceSummary spending;
  final List<StreakEntry> topStreaks;

  int get tasksCompleted => days.fold(0, (s, d) => s + d.tasksDone);
  int get focusMinutes => days.fold(0, (s, d) => s + d.focusMinutes);
  int get workoutMinutes => days.fold(0, (s, d) => s + d.workoutMinutes);
  int get averageWaterMl => days.isEmpty ? 0 : (days.fold(0, (s, d) => s + d.waterMl) / days.length).round();

  int get averageScore {
    final elapsed = days.where((d) => !d.day.isAfter(DateTime.now())).toList();
    if (elapsed.isEmpty) return 0;
    return (elapsed.fold(0, (s, d) => s + d.score) / elapsed.length).round();
  }

  double get habitRate {
    final done = days.fold(0, (s, d) => s + d.habitsDone);
    final total = days.fold(0, (s, d) => s + d.habitsTotal);
    return total == 0 ? 0 : done / total;
  }

  DayMetrics? get bestDay {
    if (days.isEmpty) return null;
    return days.reduce((a, b) => b.score > a.score ? b : a);
  }
}

abstract final class InsightsBuilder {
  static InsightsData build({
    required DateRange range,
    required DateTime today,
    required List<Task> tasks,
    required List<FocusSession> sessions,
    required List<Habit> habits,
    required Map<String, Map<String, int>> habitLogs,
    required List<WaterLog> water,
    required List<Workout> workouts,
    required List<MoneyTransaction> transactions,
    required int focusGoalMinutes,
  }) {
    final focusByDay = FocusStats.minutesByDay(sessions);
    final waterByDay = HealthStats.waterByDay(water);
    final workoutByDay = HealthStats.workoutMinutesByDay(workouts);
    final spentByDay = <String, int>{};
    for (final t in transactions.where((t) => t.isExpense)) {
      final k = Dates.dayKey(t.occurredAt);
      spentByDay[k] = (spentByDay[k] ?? 0) + t.amountMinor;
    }

    final days = <DayMetrics>[];
    for (final day in range.days) {
      final key = Dates.dayKey(day);
      final (tDone, tTotal) = TaskQueries.completionOn(tasks, day);
      final (hDone, hTotal) = HabitCalculator.completionOn(habits, habitLogs, day);
      final focus = focusByDay[key] ?? 0;
      days.add(DayMetrics(
        day: day,
        tasksDone: tDone,
        tasksTotal: tTotal,
        focusMinutes: focus,
        habitsDone: hDone,
        habitsTotal: hTotal,
        waterMl: waterByDay[key] ?? 0,
        workoutMinutes: workoutByDay[key] ?? 0,
        spentMinor: spentByDay[key] ?? 0,
        score: ProductivityCalculator.score(
          tasksDone: tDone,
          tasksTotal: tTotal,
          focusMinutes: focus,
          focusGoalMinutes: focusGoalMinutes,
          habitsDone: hDone,
          habitsTotal: hTotal,
        ),
      ));
    }

    final streaks = [
      for (final h in habits.where((h) => !h.archived))
        StreakEntry(h, HabitCalculator.stats(h, habitLogs[h.id] ?? const {}, today).currentStreak),
    ]..sort((a, b) => b.streak.compareTo(a.streak));

    return InsightsData(
      range: range,
      days: days,
      spending: FinanceSummary.of(transactions),
      topStreaks: streaks.where((s) => s.streak > 0).take(5).toList(),
    );
  }
}
