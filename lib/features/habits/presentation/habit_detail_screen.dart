import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/icon_registry.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/habit.dart';
import 'habit_providers.dart';

class HabitDetailScreen extends ConsumerWidget {
  const HabitDetailScreen({super.key, required this.habitId});

  final String habitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<Habit?>(habitByIdProvider(habitId), (previous, next) {
      if (previous != null && next == null && context.canPop()) context.pop();
    });
    final habit = ref.watch(habitByIdProvider(habitId));
    final loading = !ref.watch(allHabitsProvider).hasValue;
    if (habit == null) {
      return Scaffold(
        appBar: AppBar(),
        body: loading
            ? const LoadingWidget()
            : const EmptyStateWidget(icon: Icons.search_off_rounded, title: 'Habit not found'),
      );
    }
    final today = ref.watch(currentDayProvider);
    final byDay = ref.watch(habitLogIndexProvider)[habit.id] ?? const <String, int>{};
    final stats = HabitCalculator.stats(habit, byDay, today);
    final color = Color(habit.color);
    final isBad = habit.kind == HabitKind.bad;

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(Routes.habitEditorFor(id: habit.id)),
          ),
          gap8,
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        children: [
          Row(
            children: [
              IconBadge(icon: IconRegistry.of(habit.icon), color: color, size: 56),
              gap16,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(habit.name, style: context.textTheme.headlineSmall),
                    gap4,
                    Text(
                      '${habit.kind.label} · ${habit.scheduleLabel}'
                      '${habit.reminderMinutes == null ? '' : ' · ${Fmt.minuteOfDay(habit.reminderMinutes!)}'}',
                      style: context.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (habit.description != null) ...[
            gap16,
            AppCard(
              color: color.withValues(alpha: 0.08),
              borderColor: color.withValues(alpha: 0.25),
              child: Row(
                children: [
                  Icon(Icons.format_quote_rounded, color: color),
                  gap12,
                  Expanded(child: Text(habit.description!, style: context.textTheme.bodyMedium)),
                ],
              ),
            ),
          ],
          gap20,
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.5,
            children: [
              _StatCard(
                icon: isBad ? Icons.shield_rounded : Icons.local_fire_department_rounded,
                color: isBad ? AppColors.success : AppColors.workout,
                value: '${stats.currentStreak}',
                label: isBad ? 'Days clean' : 'Current streak',
              ),
              _StatCard(
                icon: Icons.emoji_events_rounded,
                color: AppColors.warning,
                value: '${stats.bestStreak}',
                label: 'Best streak',
              ),
              _StatCard(
                icon: Icons.insights_rounded,
                color: color,
                value: Fmt.percent(stats.completionRate),
                label: isBad ? 'Clean days (30d)' : 'Completion (30d)',
              ),
              _StatCard(
                icon: isBad ? Icons.report_gmailerrorred_rounded : Icons.done_all_rounded,
                color: isBad ? AppColors.error : AppColors.success,
                value: '${stats.totalCompletions}',
                label: isBad ? 'Total slips' : 'Total check-ins',
              ),
            ],
          ),
          gap24,
          const SectionHeader(title: 'Last 16 weeks'),
          AppCard(child: _Heatmap(habit: habit, byDay: byDay, today: today, color: color)),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.icon, required this.color, required this.value, required this.label});

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 22),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: context.textTheme.titleLarge),
              Text(label, style: context.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ],
      ),
    );
  }
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.habit, required this.byDay, required this.today, required this.color});

  final Habit habit;
  final Map<String, int> byDay;
  final DateTime today;
  final Color color;

  static const _weeks = 16;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final firstMonday = Dates.addDays(Dates.startOfWeek(today), -7 * (_weeks - 1));
    final created = Dates.dateOnly(habit.createdAt);

    Color cellColor(DateTime day) {
      if (day.isAfter(today)) return Colors.transparent;
      if (day.isBefore(created)) return p.surfaceAlt.withValues(alpha: 0.4);
      final count = byDay[Dates.dayKey(day)] ?? 0;
      if (habit.kind == HabitKind.bad) {
        return count > 0 ? AppColors.error : AppColors.success.withValues(alpha: 0.55);
      }
      if (!habit.isScheduledOn(day)) return p.surfaceAlt.withValues(alpha: 0.4);
      if (count == 0) return p.surfaceAlt;
      final ratio = (count / habit.targetCount).clamp(0.0, 1.0).toDouble();
      return color.withValues(alpha: 0.3 + 0.7 * ratio);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 4.0;
        final cell = (constraints.maxWidth - gap * (_weeks - 1)) / _weeks;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (var w = 0; w < _weeks; w++)
                  Padding(
                    padding: EdgeInsets.only(right: w == _weeks - 1 ? 0 : gap),
                    child: Column(
                      children: [
                        for (var d = 0; d < 7; d++)
                          Container(
                            width: cell,
                            height: cell,
                            margin: EdgeInsets.only(bottom: d == 6 ? 0 : gap),
                            decoration: BoxDecoration(
                              color: cellColor(Dates.addDays(firstMonday, w * 7 + d)),
                              borderRadius: BorderRadius.circular(cell * 0.25),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            gap12,
            Row(
              children: [
                Text(Fmt.shortDate(firstMonday), style: context.textTheme.labelSmall),
                const Spacer(),
                Text('Today', style: context.textTheme.labelSmall),
              ],
            ),
          ],
        );
      },
    );
  }
}
