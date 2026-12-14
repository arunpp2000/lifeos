import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/states.dart';
import '../data/drift_habit_repository.dart';
import '../domain/habit.dart';
import '../domain/habit_repository.dart';

final habitRepositoryProvider = Provider<HabitRepository>(
  (ref) => DriftHabitRepository(ref.watch(databaseProvider)),
);

final habitUseCasesProvider = Provider<HabitUseCases>(
  (ref) => HabitUseCases(ref.watch(habitRepositoryProvider), ref.watch(reminderSchedulerProvider)),
);

/// Active (non-archived) habits.
final habitsProvider = StreamProvider<List<Habit>>(
  (ref) => ref.watch(habitRepositoryProvider).watchHabits(),
);

final allHabitsProvider = StreamProvider<List<Habit>>(
  (ref) => ref.watch(habitRepositoryProvider).watchHabits(includeArchived: true),
);

final habitLogsProvider = StreamProvider<List<HabitLog>>(
  (ref) => ref.watch(habitRepositoryProvider).watchLogs(),
);

/// habitId → (dayKey → completions)
final habitLogIndexProvider = Provider<Map<String, Map<String, int>>>((ref) {
  final logs = ref.watch(habitLogsProvider).dataOrNull ?? const <HabitLog>[];
  final index = <String, Map<String, int>>{};
  for (final l in logs) {
    (index[l.habitId] ??= <String, int>{})[Dates.dayKey(l.day)] = l.completions;
  }
  return index;
});

/// Status of every active habit for today (scheduled or not).
final todayHabitStatusesProvider = Provider<AsyncValue<List<HabitDayStatus>>>((ref) {
  final habitsAsync = ref.watch(habitsProvider);
  final logsAsync = ref.watch(habitLogsProvider);
  if (habitsAsync.hasError) return AsyncError(habitsAsync.error!, habitsAsync.stackTrace ?? StackTrace.current);
  final habits = habitsAsync.dataOrNull;
  if (habits == null || !logsAsync.hasValue) return const AsyncLoading();
  final index = ref.watch(habitLogIndexProvider);
  final today = ref.watch(currentDayProvider);
  final key = Dates.dayKey(today);
  return AsyncData([
    for (final h in habits)
      HabitDayStatus(
        habit: h,
        completions: index[h.id]?[key] ?? 0,
        stats: HabitCalculator.stats(h, index[h.id] ?? const {}, today),
        recent: HabitCalculator.recent(index[h.id] ?? const {}, today),
      ),
  ]);
});

/// (done, scheduled) for today.
final todayHabitCompletionProvider = Provider<(int, int)>((ref) {
  final habits = ref.watch(habitsProvider).dataOrNull ?? const <Habit>[];
  final index = ref.watch(habitLogIndexProvider);
  return HabitCalculator.completionOn(habits, index, ref.watch(currentDayProvider));
});

final habitByIdProvider = Provider.family<Habit?, String>((ref, id) {
  for (final h in ref.watch(allHabitsProvider).dataOrNull ?? const <Habit>[]) {
    if (h.id == id) return h;
  }
  return null;
});
