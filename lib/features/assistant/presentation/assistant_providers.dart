import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../focus/presentation/focus_providers.dart';
import '../../habits/domain/habit.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../health/presentation/health_providers.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../medicine/domain/medicine.dart';
import '../../medicine/presentation/medicine_providers.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/task_providers.dart';
import '../data/assistant_repository_impl.dart';
import '../domain/assistant.dart';

final assistantRepositoryProvider = Provider<AssistantRepository>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return AssistantRepositoryImpl(
    db: ref.watch(databaseProvider),
    dio: ref.watch(dioProvider),
    endpoint: ref.watch(settingsProvider.select((s) => s.assistantEndpoint)).trim(),
    idToken: auth.idToken,
  );
});

final chatMessagesProvider = StreamProvider<List<ChatMessage>>(
  (ref) => ref.watch(assistantRepositoryProvider).watchMessages(),
);

/// A compact, privacy-conscious snapshot of the user's day sent with each
/// question so the assistant can give personal answers.
final assistantContextProvider = Provider<Map<String, Object?>>((ref) {
  final settings = ref.watch(settingsProvider);
  final today = ref.watch(currentDayProvider);
  final tasks = ref.watch(todayTasksProvider).dataOrNull ?? const <Task>[];
  final habits = ref.watch(todayHabitStatusesProvider).dataOrNull ?? const <HabitDayStatus>[];
  final doses = ref.watch(todayDosesProvider).dataOrNull ?? const <MedicineDose>[];
  final week = ref.watch(insightsProvider(InsightsPeriod.week)).dataOrNull;
  final money = ref.watch(moneyFormatterProvider);

  return {
    'date': Fmt.dayHeader(today),
    'localTime': Fmt.time(DateTime.now()),
    'name': settings.firstName.isEmpty ? null : settings.firstName,
    'productivityScoreToday': ref.watch(todayScoreProvider),
    'tasksToday': [
      for (final t in tasks.take(20))
        {
          'title': t.title,
          'done': t.isCompleted,
          'priority': t.priority.name,
          if (t.startTime != null) 'start': Fmt.time(t.startTime!),
          if (t.estimatedMinutes != null) 'estimateMinutes': t.estimatedMinutes,
          if (t.isOverdueOn(today)) 'overdue': true,
        },
    ],
    'habitsToday': [
      for (final h in habits)
        {
          'name': h.habit.name,
          'type': h.habit.kind.name,
          'done': h.isDone,
          'streak': h.stats.currentStreak,
        },
    ],
    'focus': {
      'minutesToday': ref.watch(todayFocusMinutesProvider),
      'goalMinutes': settings.focusGoalMinutes,
    },
    'health': {
      'waterMl': ref.watch(todayWaterMlProvider),
      'waterGoalMl': settings.waterGoalMl,
      'workoutMinutes': ref.watch(todayWorkoutMinutesProvider),
      'workoutGoalMinutes': settings.workoutGoalMinutes,
    },
    'medicineDosesPending': doses.where((d) => d.status == DoseStatus.pending).length,
    'spending': {
      'today': money.format(ref.watch(todaySummaryProvider).spentMinor),
      'thisMonth': money.format(ref.watch(monthSummaryProvider).spentMinor),
      if (settings.monthlyBudgetMinor > 0) 'monthlyBudget': money.format(settings.monthlyBudgetMinor),
    },
    if (week != null)
      'last7Days': {
        'averageScore': week.averageScore,
        'tasksCompleted': week.tasksCompleted,
        'focusMinutes': week.focusMinutes,
        'habitCompletionRate': (week.habitRate * 100).round(),
      },
  };
});
