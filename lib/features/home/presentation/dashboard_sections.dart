import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/icon_registry.dart';
import '../../../core/widgets/widgets.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../finance/presentation/finance_screen.dart';
import '../../focus/domain/focus_session.dart';
import '../../focus/presentation/focus_providers.dart';
import '../../focus/presentation/focus_timer_controller.dart';
import '../../habits/domain/habit.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../health/presentation/health_providers.dart';
import '../../insights/domain/insights.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../medicine/domain/medicine.dart';
import '../../medicine/presentation/medicine_providers.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/task_providers.dart';
import '../../tasks/presentation/widgets/task_tile.dart';
import '../domain/dashboard_section.dart';

extension DashboardSectionUi on DashboardSection {
  IconData get icon => switch (this) {
        DashboardSection.overview => Icons.dashboard_rounded,
        DashboardSection.priorities => Icons.flag_rounded,
        DashboardSection.focus => Icons.bolt_rounded,
        DashboardSection.health => Icons.favorite_rounded,
        DashboardSection.finance => Icons.account_balance_wallet_rounded,
        DashboardSection.habits => Icons.repeat_rounded,
        DashboardSection.reminders => Icons.notifications_active_rounded,
        DashboardSection.weekly => Icons.insights_rounded,
      };

  Widget build() => switch (this) {
        DashboardSection.overview => const OverviewSection(),
        DashboardSection.priorities => const PrioritiesSection(),
        DashboardSection.focus => const FocusSummarySection(),
        DashboardSection.health => const HealthSummarySection(),
        DashboardSection.finance => const FinanceSummarySection(),
        DashboardSection.habits => const HabitProgressSection(),
        DashboardSection.reminders => const RemindersSection(),
        DashboardSection.weekly => const WeeklyProgressSection(),
      };
}

// ─────────────────────────── A. Today's overview ───────────────────────────

class OverviewSection extends ConsumerWidget {
  const OverviewSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final score = ref.watch(todayScoreProvider);
    final (tasksDone, tasksTotal) = ref.watch(todayTaskCompletionProvider);
    final focus = ref.watch(todayFocusMinutesProvider);
    final (habitsDone, habitsTotal) = ref.watch(todayHabitCompletionProvider);
    final water = ref.watch(todayWaterMlProvider);
    final workout = ref.watch(todayWorkoutMinutesProvider);

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              ProgressRing(
                progress: score / 100,
                color: AppColors.primary,
                size: 104,
                strokeWidth: 10,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$score', style: context.textTheme.headlineMedium),
                    Text('score', style: context.textTheme.labelSmall),
                  ],
                ),
              ),
              gap20,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ProductivityCalculator.label(score), style: context.textTheme.titleLarge),
                    gap6,
                    Text(
                      tasksTotal == 0 && habitsTotal == 0
                          ? 'Add a task or habit to start scoring your day.'
                          : 'Based on tasks, focus and habits so far today.',
                      style: context.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          gap20,
          _GoalRow(
            icon: Icons.task_alt_rounded,
            color: AppColors.tasks,
            label: 'Tasks',
            value: '$tasksDone/${tasksTotal == 0 ? settings.dailyTaskGoal : tasksTotal}',
            progress: tasksTotal == 0 ? 0 : tasksDone / tasksTotal,
            onTap: () => context.go(Routes.tasks),
          ),
          _GoalRow(
            icon: Icons.bolt_rounded,
            color: AppColors.focus,
            label: 'Focus',
            value: '${Fmt.minutes(focus)} / ${Fmt.minutes(settings.focusGoalMinutes)}',
            progress: settings.focusGoalMinutes == 0 ? 0 : focus / settings.focusGoalMinutes,
            onTap: () => context.go(Routes.focus),
          ),
          _GoalRow(
            icon: Icons.repeat_rounded,
            color: AppColors.habits,
            label: 'Habits',
            value: '$habitsDone/$habitsTotal',
            progress: habitsTotal == 0 ? 0 : habitsDone / habitsTotal,
            onTap: () => context.push(Routes.habits),
          ),
          _GoalRow(
            icon: Icons.water_drop_rounded,
            color: AppColors.water,
            label: 'Water',
            value: '${Fmt.ml(water)} / ${Fmt.ml(settings.waterGoalMl)}',
            progress: settings.waterGoalMl == 0 ? 0 : water / settings.waterGoalMl,
            onTap: () => context.push(Routes.health),
          ),
          _GoalRow(
            icon: Icons.fitness_center_rounded,
            color: AppColors.workout,
            label: 'Workout',
            value: '${Fmt.minutes(workout)} / ${Fmt.minutes(settings.workoutGoalMinutes)}',
            progress: settings.workoutGoalMinutes == 0 ? 0 : workout / settings.workoutGoalMinutes,
            onTap: () => context.push(Routes.health),
            isLast: true,
          ),
        ],
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.progress,
    required this.onTap,
    this.isLast = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final double progress;
  final VoidCallback onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final done = progress >= 1;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Padding(
        padding: EdgeInsets.only(top: 6, bottom: isLast ? 0 : 6),
        child: Row(
          children: [
            Icon(done ? Icons.check_circle_rounded : icon, size: 18, color: done ? AppColors.success : color),
            gap12,
            SizedBox(width: 64, child: Text(label, style: context.textTheme.labelLarge)),
            Expanded(child: AnimatedProgressBar(value: progress, color: color, height: 6)),
            gap12,
            Text(value, style: context.textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── B. Today's priorities ───────────────────────────

class PrioritiesSection extends ConsumerWidget {
  const PrioritiesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(todayTasksProvider).dataOrNull ?? const <Task>[];
    final open = tasks.where((t) => !t.isCompleted).toList()
      ..sort((a, b) {
        final p = b.priority.index.compareTo(a.priority.index);
        return p != 0 ? p : a.createdAt.compareTo(b.createdAt);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: "Today's priorities",
          actionLabel: 'All tasks',
          onAction: () => context.go(Routes.tasks),
        ),
        if (open.isEmpty)
          AppCard(
            onTap: () => context.push(Routes.taskEditorFor(date: Dates.today())),
            child: Row(
              children: [
                const IconBadge(icon: Icons.add_task_rounded, color: AppColors.tasks),
                gap12,
                Expanded(
                  child: Text(
                    tasks.isEmpty ? 'Plan your day — add your first task' : 'Everything done. Enjoy the momentum!',
                    style: context.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          )
        else
          for (final t in open.take(4))
            Padding(padding: const EdgeInsets.only(bottom: 8), child: TaskTile(task: t)),
      ],
    );
  }
}

// ─────────────────────────── C. Focus summary ───────────────────────────

class FocusSummarySection extends ConsumerWidget {
  const FocusSummarySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final minutes = ref.watch(todayFocusMinutesProvider);
    final goal = ref.watch(settingsProvider.select((s) => s.focusGoalMinutes));
    final sessions = ref.watch(todayFocusSessionsProvider).dataOrNull ?? const <FocusSession>[];
    final timer = ref.watch(focusTimerProvider);

    return DashboardCard(
      title: 'Focus',
      subtitle: timer.isActive
          ? '${timer.phase == FocusPhase.onBreak ? 'On break' : 'In session'} · ${Fmt.clock(timer.remaining.isNegative ? Duration.zero : timer.remaining)} left'
          : '${sessions.length} session${sessions.length == 1 ? '' : 's'} today',
      icon: Icons.bolt_rounded,
      accent: AppColors.focus,
      onTap: () => context.go(Routes.focus),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Fmt.minutes(minutes), style: context.textTheme.headlineSmall),
                Text('of ${Fmt.minutes(goal)} goal', style: context.textTheme.bodySmall),
                gap12,
                AnimatedProgressBar(value: goal == 0 ? 0 : minutes / goal, color: AppColors.focus),
              ],
            ),
          ),
          gap20,
          TintedIconButton(
            icon: timer.isActive ? Icons.timer_rounded : Icons.play_arrow_rounded,
            color: AppColors.focus,
            size: 52,
            tooltip: timer.isActive ? 'Open timer' : 'Start focus',
            onPressed: () {
              if (!timer.isActive) ref.read(focusTimerProvider.notifier).start();
              context.go(Routes.focus);
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── D. Health summary ───────────────────────────

class HealthSummarySection extends ConsumerWidget {
  const HealthSummarySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final water = ref.watch(todayWaterMlProvider);
    final workout = ref.watch(todayWorkoutMinutesProvider);

    return DashboardCard(
      title: 'Health',
      icon: Icons.favorite_rounded,
      accent: AppColors.health,
      onTap: () => context.push(Routes.health),
      child: Row(
        children: [
          Expanded(
            child: _HealthMetric(
              icon: Icons.water_drop_rounded,
              color: AppColors.water,
              value: Fmt.ml(water),
              label: 'of ${Fmt.ml(settings.waterGoalMl)}',
              progress: settings.waterGoalMl == 0 ? 0 : water / settings.waterGoalMl,
              action: TintedIconButton(
                icon: Icons.add_rounded,
                color: AppColors.water,
                size: 34,
                tooltip: 'Add 250 ml',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.read(healthRepositoryProvider).addWater(250);
                  showAppSnack(context, '+250 ml water logged');
                },
              ),
            ),
          ),
          gap16,
          Expanded(
            child: _HealthMetric(
              icon: Icons.fitness_center_rounded,
              color: AppColors.workout,
              value: Fmt.minutes(workout),
              label: 'of ${Fmt.minutes(settings.workoutGoalMinutes)}',
              progress: settings.workoutGoalMinutes == 0 ? 0 : workout / settings.workoutGoalMinutes,
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthMetric extends StatelessWidget {
  const _HealthMetric({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.progress,
    this.action,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final double progress;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const Spacer(),
            if (action != null) action!,
          ],
        ),
        gap8,
        Text(value, style: context.textTheme.titleLarge),
        Text(label, style: context.textTheme.bodySmall),
        gap8,
        AnimatedProgressBar(value: progress, color: color, height: 6),
      ],
    );
  }
}

// ─────────────────────────── E. Financial summary ───────────────────────────

class FinanceSummarySection extends ConsumerWidget {
  const FinanceSummarySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyFormatterProvider);
    final today = ref.watch(todaySummaryProvider);
    final month = ref.watch(monthSummaryProvider);
    final budget = ref.watch(settingsProvider.select((s) => s.monthlyBudgetMinor));
    final ratio = budget == 0 ? 0.0 : month.spentMinor / budget;

    return DashboardCard(
      title: 'Money',
      icon: Icons.account_balance_wallet_rounded,
      accent: AppColors.finance,
      onTap: () => context.push(Routes.finance),
      trailing: TintedIconButton(
        icon: Icons.add_rounded,
        color: AppColors.finance,
        size: 34,
        tooltip: 'Add expense',
        onPressed: () => showTransactionSheet(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: StatTile(value: money.compact(today.spentMinor), label: 'Spent today')),
              Expanded(child: StatTile(value: money.compact(month.spentMinor), label: 'This month')),
            ],
          ),
          if (budget > 0) ...[
            gap16,
            AnimatedProgressBar(
              value: ratio,
              color: ratio >= 1 ? AppColors.error : (ratio >= 0.8 ? AppColors.warning : AppColors.finance),
            ),
            gap6,
            Text(
              ratio >= 1
                  ? 'Over budget by ${money.format(month.spentMinor - budget)}'
                  : '${money.format(budget - month.spentMinor)} left of ${money.format(budget)}',
              style: context.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────── F. Habit progress ───────────────────────────

class HabitProgressSection extends ConsumerWidget {
  const HabitProgressSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statuses = ref.watch(todayHabitStatusesProvider).dataOrNull ?? const <HabitDayStatus>[];
    final today = Dates.today();
    final scheduled = statuses.where((s) => s.habit.isScheduledOn(today)).toList();
    final useCases = ref.read(habitUseCasesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: 'Habits', actionLabel: 'View all', onAction: () => context.push(Routes.habits)),
        if (scheduled.isEmpty)
          AppCard(
            onTap: () => context.push(Routes.habitEditor),
            child: Row(
              children: [
                const IconBadge(icon: Icons.auto_awesome_rounded, color: AppColors.habits),
                gap12,
                Expanded(child: Text('Start a habit you want to build or break', style: context.textTheme.bodyMedium)),
              ],
            ),
          )
        else
          SizedBox(
            height: 128,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: scheduled.length,
              separatorBuilder: (_, __) => gap12,
              itemBuilder: (context, i) {
                final s = scheduled[i];
                final color = Color(s.habit.color);
                final isBad = s.habit.kind == HabitKind.bad;
                return SizedBox(
                  width: 104,
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    onTap: isBad
                        ? () => context.push(Routes.habitDetailFor(s.habit.id))
                        : () {
                            HapticFeedback.lightImpact();
                            useCases.increment(s.habit, today);
                          },
                    onLongPress: () => context.push(Routes.habitDetailFor(s.habit.id)),
                    child: Column(
                      children: [
                        ProgressRing(
                          progress: s.progress,
                          color: isBad ? (s.isDone ? AppColors.success : AppColors.error) : color,
                          size: 52,
                          strokeWidth: 5,
                          child: s.isDone && !isBad
                              ? const Icon(Icons.check_rounded, color: AppColors.success)
                              : Icon(IconRegistry.of(s.habit.icon), color: color, size: 22),
                        ),
                        gap8,
                        Text(
                          s.habit.name,
                          style: context.textTheme.labelMedium?.copyWith(color: context.palette.textPrimary),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────── G. Upcoming reminders ───────────────────────────

class _ReminderItem {
  const _ReminderItem({
    required this.at,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final DateTime at;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class RemindersSection extends ConsumerWidget {
  const RemindersSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final horizon = now.add(const Duration(hours: 24));
    final doses = ref.watch(todayDosesProvider).dataOrNull ?? const <MedicineDose>[];
    final tasks = ref.watch(tasksProvider).dataOrNull ?? const <Task>[];

    final items = <_ReminderItem>[
      for (final d in doses)
        if (d.status == DoseStatus.pending || d.status == DoseStatus.missed)
          _ReminderItem(
            at: d.scheduledAt,
            icon: Icons.medication_rounded,
            color: d.status == DoseStatus.missed ? AppColors.error : AppColors.medicine,
            title: d.medicine.name,
            subtitle: d.status == DoseStatus.missed
                ? 'Missed · ${d.medicine.dosage}'
                : (d.medicine.dosage.isEmpty ? 'Medicine' : d.medicine.dosage),
            onTap: () => context.push(Routes.medicine),
          ),
      for (final t in tasks)
        if (!t.isCompleted)
          if ((t.startTime ?? t.reminderAt) case final at?)
            if (at.isAfter(now.subtract(const Duration(minutes: 30))) && at.isBefore(horizon))
              _ReminderItem(
                at: at,
                icon: t.startTime != null ? Icons.event_rounded : Icons.notifications_rounded,
                color: AppColors.tasks,
                title: t.title,
                subtitle: t.startTime != null
                    ? (t.endTime != null ? 'Until ${Fmt.time(t.endTime!)}' : 'Event')
                    : 'Task reminder',
                onTap: () => context.push(Routes.taskEditorFor(id: t.id)),
              ),
    ]..sort((a, b) => a.at.compareTo(b.at));

    return DashboardCard(
      title: 'Upcoming',
      subtitle: 'Next 24 hours',
      icon: Icons.notifications_active_rounded,
      accent: AppColors.medicine,
      child: items.isEmpty
          ? Text('Nothing scheduled. Add medicine or timed tasks to see them here.', style: context.textTheme.bodySmall)
          : Column(
              children: [
                for (final i in items.take(5))
                  NotificationTile(
                    dense: true,
                    icon: i.icon,
                    accent: i.color,
                    title: i.title,
                    subtitle: i.subtitle,
                    time: Dates.isSameDay(i.at, now) ? Fmt.time(i.at) : '${Fmt.relativeDay(i.at)} ${Fmt.time(i.at)}',
                    onTap: i.onTap,
                  ),
              ],
            ),
    );
  }
}

// ─────────────────────────── H. Weekly progress ───────────────────────────

class WeeklyProgressSection extends ConsumerWidget {
  const WeeklyProgressSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(insightsProvider(InsightsPeriod.week)).dataOrNull;
    return DashboardCard(
      title: 'This week',
      subtitle: week == null ? null : 'Average score ${week.averageScore}',
      icon: Icons.insights_rounded,
      accent: AppColors.primary,
      onTap: () => context.go(Routes.insights),
      child: week == null
          ? const LoadingWidget(compact: true)
          : CustomBarChart(
              values: [for (final d in week.days) d.score.toDouble()],
              labels: [for (final d in week.days) Fmt.weekdayLetter(d.day)],
              color: AppColors.primary,
              highlightIndex: week.days.length - 1,
              maxY: 100,
              height: 140,
            ),
    );
  }
}
