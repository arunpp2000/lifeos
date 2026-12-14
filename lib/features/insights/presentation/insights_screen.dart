import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/icon_registry.dart';
import '../../../core/widgets/widgets.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/finance_providers.dart';
import '../domain/insights.dart';
import 'insights_providers.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  InsightsPeriod _period = InsightsPeriod.week;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(insightsProvider(_period));
    final money = ref.watch(moneyFormatterProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: AsyncValueView<InsightsData>(
        value: data,
        data: (d) {
          final labels = [
            for (final m in d.days)
              _period == InsightsPeriod.week ? Fmt.weekdayLetter(m.day) : '${m.day.day}',
          ];
          final best = d.bestDay;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            children: [
              PillSelector<InsightsPeriod>(
                options: InsightsPeriod.values,
                selected: _period,
                labelOf: (p) => p.label,
                onChanged: (p) => setState(() => _period = p),
              ),
              gap16,
              DashboardCard(
                title: 'Productivity score',
                subtitle: 'Tasks 40% · Focus 30% · Habits 30%',
                icon: Icons.auto_graph_rounded,
                accent: AppColors.primary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${d.averageScore}', style: context.textTheme.displaySmall),
                        gap8,
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text('avg · ${ProductivityCalculator.label(d.averageScore)}', style: context.textTheme.bodySmall),
                        ),
                      ],
                    ),
                    gap16,
                    CustomLineChart(
                      values: [for (final m in d.days) m.score.toDouble()],
                      labels: labels,
                      color: AppColors.primary,
                      maxY: 100,
                    ),
                    if (best != null && best.score > 0) ...[
                      gap12,
                      Text(
                        'Best day: ${Fmt.relativeDay(best.day)} with a score of ${best.score}',
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              gap16,
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      icon: Icons.task_alt_rounded,
                      color: AppColors.tasks,
                      value: '${d.tasksCompleted}',
                      label: 'Tasks done',
                    ),
                  ),
                  gap12,
                  Expanded(
                    child: _MiniStat(
                      icon: Icons.bolt_rounded,
                      color: AppColors.focus,
                      value: Fmt.minutes(d.focusMinutes),
                      label: 'Focused',
                    ),
                  ),
                  gap12,
                  Expanded(
                    child: _MiniStat(
                      icon: Icons.repeat_rounded,
                      color: AppColors.habits,
                      value: Fmt.percent(d.habitRate),
                      label: 'Habits',
                    ),
                  ),
                ],
              ),
              gap16,
              DashboardCard(
                title: 'Tasks completed',
                icon: Icons.task_alt_rounded,
                accent: AppColors.tasks,
                child: CustomBarChart(
                  values: [for (final m in d.days) m.tasksDone.toDouble()],
                  labels: labels,
                  color: AppColors.tasks,
                  highlightIndex: d.days.length - 1,
                ),
              ),
              gap16,
              DashboardCard(
                title: 'Focus time',
                icon: Icons.bolt_rounded,
                accent: AppColors.focus,
                child: CustomBarChart(
                  values: [for (final m in d.days) m.focusMinutes.toDouble()],
                  labels: labels,
                  color: AppColors.focus,
                  highlightIndex: d.days.length - 1,
                  valueLabel: (v) => Fmt.minutes(v.round()),
                ),
              ),
              gap16,
              DashboardCard(
                title: 'Habit streaks',
                icon: Icons.local_fire_department_rounded,
                accent: AppColors.workout,
                child: d.topStreaks.isEmpty
                    ? Text('Complete habits on consecutive days to build streaks.', style: context.textTheme.bodySmall)
                    : Column(
                        children: [
                          for (final s in d.topStreaks)
                            NotificationTile(
                              dense: true,
                              icon: IconRegistry.of(s.habit.icon),
                              accent: Color(s.habit.color),
                              title: s.habit.name,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.local_fire_department_rounded, color: AppColors.workout, size: 18),
                                  const SizedBox(width: 2),
                                  Text('${s.streak}', style: context.textTheme.titleSmall),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              gap16,
              DashboardCard(
                title: 'Spending',
                subtitle: '${money.format(d.spending.spentMinor)} spent',
                icon: Icons.account_balance_wallet_rounded,
                accent: AppColors.finance,
                child: d.spending.spentMinor == 0
                    ? Text('No expenses recorded in this period.', style: context.textTheme.bodySmall)
                    : Row(
                        children: [
                          CustomPieChart(
                            size: 120,
                            segments: [
                              for (final e in d.spending.topCategories)
                                PieSegment(
                                  label: FinanceCategories.of(e.key).label,
                                  value: e.value.toDouble(),
                                  color: FinanceCategories.of(e.key).uiColor,
                                ),
                            ],
                          ),
                          gap20,
                          Expanded(
                            child: Column(
                              children: [
                                for (final e in d.spending.topCategories.take(4))
                                  ChartLegendItem(
                                    color: FinanceCategories.of(e.key).uiColor,
                                    label: FinanceCategories.of(e.key).label,
                                    value: money.compact(e.value),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              gap16,
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      icon: Icons.water_drop_rounded,
                      color: AppColors.water,
                      value: Fmt.ml(d.averageWaterMl),
                      label: 'Avg water / day',
                    ),
                  ),
                  gap12,
                  Expanded(
                    child: _MiniStat(
                      icon: Icons.fitness_center_rounded,
                      color: AppColors.workout,
                      value: Fmt.minutes(d.workoutMinutes),
                      label: 'Workouts',
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.color, required this.value, required this.label});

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
        children: [
          Icon(icon, color: color, size: 20),
          gap12,
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: context.textTheme.titleLarge),
          ),
          Text(
            label,
            style: context.textTheme.bodySmall?.copyWith(color: context.palette.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
