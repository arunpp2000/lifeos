import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/states.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../focus/presentation/focus_providers.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../health/presentation/health_providers.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../tasks/presentation/task_providers.dart';
import '../domain/insights.dart';

enum InsightsPeriod {
  week('7 days', 7),
  month('30 days', 30);

  const InsightsPeriod(this.label, this.days);
  final String label;
  final int days;
}

/// Combines every module's data for the selected period.
final insightsProvider = Provider.family<AsyncValue<InsightsData>, InsightsPeriod>((ref, period) {
  final today = ref.watch(currentDayProvider);
  final range = DateRange.lastDays(period.days, today);

  final tasks = ref.watch(tasksProvider);
  final sessions = ref.watch(focusSessionsInRangeProvider(range));
  final habits = ref.watch(habitsProvider);
  final logs = ref.watch(habitLogsProvider);
  final water = ref.watch(waterInRangeProvider(range));
  final workouts = ref.watch(workoutsInRangeProvider(range));
  final txs = ref.watch(transactionsInRangeProvider(range));
  final focusGoal = ref.watch(settingsProvider.select((s) => s.focusGoalMinutes));

  final all = <AsyncValue<Object?>>[tasks, sessions, habits, logs, water, workouts, txs];
  for (final a in all) {
    if (a.hasError && !a.hasValue) {
      return AsyncError(a.error!, a.stackTrace ?? StackTrace.current);
    }
  }

  final t = tasks.dataOrNull;
  final s = sessions.dataOrNull;
  final h = habits.dataOrNull;
  final w = water.dataOrNull;
  final wo = workouts.dataOrNull;
  final tx = txs.dataOrNull;
  if (t == null || s == null || h == null || w == null || wo == null || tx == null || !logs.hasValue) {
    return const AsyncLoading();
  }

  return AsyncData(InsightsBuilder.build(
    range: range,
    today: today,
    tasks: t,
    sessions: s,
    habits: h,
    habitLogs: ref.watch(habitLogIndexProvider),
    water: w,
    workouts: wo,
    transactions: tx,
    focusGoalMinutes: focusGoal,
  ));
});

/// Today's productivity score (0–100).
final todayScoreProvider = Provider<int>((ref) {
  final days = ref.watch(insightsProvider(InsightsPeriod.week)).dataOrNull?.days ?? const <DayMetrics>[];
  return days.isEmpty ? 0 : days.last.score;
});
