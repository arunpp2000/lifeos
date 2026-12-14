import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/widgets.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/health.dart';
import 'health_providers.dart';

class HealthScreen extends ConsumerWidget {
  const HealthScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final today = ref.watch(currentDayProvider);
    final waterMl = ref.watch(todayWaterMlProvider);
    final waterLogs = ref.watch(todayWaterProvider).dataOrNull ?? const <WaterLog>[];
    final workoutMinutes = ref.watch(todayWorkoutMinutesProvider);
    final week = DateRange.lastDays(7, today);
    final weekWater = ref.watch(waterInRangeProvider(week)).dataOrNull ?? const <WaterLog>[];
    final recentWorkouts =
        ref.watch(workoutsInRangeProvider(DateRange.lastDays(30, today))).dataOrNull ?? const <Workout>[];
    final waterByDay = HealthStats.waterByDay(weekWater);

    return Scaffold(
      appBar: AppBar(title: const Text('Health')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'health-fab',
        onPressed: () => showWorkoutSheet(context),
        icon: const Icon(Icons.fitness_center_rounded),
        label: const Text('Log workout'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        children: [
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    ProgressRing(
                      progress: settings.waterGoalMl == 0 ? 0 : waterMl / settings.waterGoalMl,
                      color: AppColors.water,
                      size: 96,
                      strokeWidth: 10,
                      child: const Icon(Icons.water_drop_rounded, color: AppColors.water, size: 32),
                    ),
                    gap20,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Water', style: context.textTheme.labelMedium),
                          gap4,
                          Text(Fmt.ml(waterMl), style: context.textTheme.headlineMedium),
                          Text('of ${Fmt.ml(settings.waterGoalMl)} goal', style: context.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit goal',
                      icon: const Icon(Icons.tune_rounded, size: 20),
                      onPressed: () async {
                        final v = await showInputDialog(
                          context,
                          title: 'Daily water goal',
                          initialValue: '${settings.waterGoalMl}',
                          suffix: 'ml',
                          numeric: true,
                        );
                        final ml = int.tryParse(v ?? '');
                        if (ml != null && ml > 0) {
                          await ref.read(settingsProvider.notifier).save((s) => s.copyWith(waterGoalMl: ml));
                        }
                      },
                    ),
                  ],
                ),
                gap20,
                Row(
                  children: [
                    for (final ml in const [150, 250, 500]) ...[
                      Expanded(
                        child: _WaterButton(
                          label: '+$ml ml',
                          onTap: () {
                            HapticFeedback.lightImpact();
                            ref.read(healthRepositoryProvider).addWater(ml);
                          },
                        ),
                      ),
                      gap8,
                    ],
                    Expanded(
                      child: _WaterButton(
                        label: 'Custom',
                        onTap: () async {
                          final v = await showInputDialog(context, title: 'Add water', suffix: 'ml', numeric: true);
                          final ml = int.tryParse(v ?? '');
                          if (ml != null && ml > 0 && ml <= 5000) {
                            await ref.read(healthRepositoryProvider).addWater(ml);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                if (waterLogs.isNotEmpty) ...[
                  gap16,
                  const Divider(),
                  for (final log in waterLogs.take(6))
                    NotificationTile(
                      dense: true,
                      icon: Icons.water_drop_outlined,
                      accent: AppColors.water,
                      title: Fmt.ml(log.amountMl),
                      time: Fmt.time(log.loggedAt),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.close_rounded, size: 18, color: context.palette.textTertiary),
                        onPressed: () => ref.read(healthRepositoryProvider).deleteWater(log.id),
                      ),
                    ),
                ],
              ],
            ),
          ),
          gap16,
          DashboardCard(
            title: 'Water this week',
            icon: Icons.bar_chart_rounded,
            accent: AppColors.water,
            child: CustomBarChart(
              values: [for (final d in week.days) (waterByDay[Dates.dayKey(d)] ?? 0).toDouble()],
              labels: [for (final d in week.days) Fmt.weekdayLetter(d)],
              color: AppColors.water,
              highlightIndex: 6,
              valueLabel: (v) => Fmt.ml(v.round()),
            ),
          ),
          gap16,
          ProgressCard(
            title: 'Workout today',
            valueLabel: Fmt.minutes(workoutMinutes),
            caption: 'Goal ${Fmt.minutes(settings.workoutGoalMinutes)}',
            progress: settings.workoutGoalMinutes == 0 ? 0 : workoutMinutes / settings.workoutGoalMinutes,
            icon: Icons.fitness_center_rounded,
            accent: AppColors.workout,
            trailing: IconButton(
              tooltip: 'Edit goal',
              icon: const Icon(Icons.tune_rounded, size: 20),
              onPressed: () async {
                final v = await showInputDialog(
                  context,
                  title: 'Daily workout goal',
                  initialValue: '${settings.workoutGoalMinutes}',
                  suffix: 'min',
                  numeric: true,
                );
                final m = int.tryParse(v ?? '');
                if (m != null && m > 0) {
                  await ref.read(settingsProvider.notifier).save((s) => s.copyWith(workoutGoalMinutes: m));
                }
              },
            ),
          ),
          gap24,
          SectionHeader(title: 'Recent workouts', actionLabel: 'Add', onAction: () => showWorkoutSheet(context)),
          if (recentWorkouts.isEmpty)
            const AppCard(
              child: EmptyStateWidget(
                icon: Icons.directions_run_rounded,
                title: 'No workouts yet',
                message: 'Log runs, gym sessions, yoga and more.',
                accent: AppColors.workout,
                compact: true,
              ),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  for (final w in recentWorkouts.take(10))
                    NotificationTile(
                      icon: w.type.icon,
                      accent: AppColors.workout,
                      title: '${w.type.label} · ${Fmt.minutes(w.durationMinutes)}',
                      subtitle: [
                        Fmt.relativeDay(w.performedAt),
                        if (w.calories != null) '${w.calories} kcal',
                        if (w.notes != null) w.notes!,
                      ].join(' · '),
                      trailing: IconButton(
                        tooltip: 'Delete',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.delete_outline_rounded, size: 20, color: context.palette.textTertiary),
                        onPressed: () => ref.read(healthRepositoryProvider).deleteWorkout(w.id),
                      ),
                    ),
                ],
              ),
            ),
          gap24,
          AppCard(
            onTap: () => context.push(Routes.diet),
            child: const Row(
              children: [
                IconBadge(icon: Icons.restaurant_rounded, color: AppColors.diet),
                gap12,
                Expanded(child: Text('Diet & nutrition')),
                Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WaterButton extends StatelessWidget {
  const _WaterButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.water.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(Radii.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: Text(
              label,
              style: context.textTheme.labelLarge?.copyWith(color: AppColors.water, fontSize: 13),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet for logging a workout. Also used by the dashboard quick-add.
Future<void> showWorkoutSheet(BuildContext context) {
  return showAppSheet<void>(context, (_) => const _WorkoutSheet());
}

class _WorkoutSheet extends ConsumerStatefulWidget {
  const _WorkoutSheet();

  @override
  ConsumerState<_WorkoutSheet> createState() => _WorkoutSheetState();
}

class _WorkoutSheetState extends ConsumerState<_WorkoutSheet> {
  WorkoutType _type = WorkoutType.run;
  int _minutes = 30;
  final _calories = TextEditingController();
  final _notes = TextEditingController();
  DateTime _day = Dates.today();
  bool _saving = false;

  @override
  void dispose() {
    _calories.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final now = DateTime.now();
    final performedAt = Dates.isSameDay(_day, now)
        ? now
        : DateTime(_day.year, _day.month, _day.day, 18);
    final notes = _notes.text.trim();
    await ref.read(healthRepositoryProvider).saveWorkout(
          Workout(
            id: Ids.newId(),
            type: _type,
            durationMinutes: _minutes,
            calories: int.tryParse(_calories.text.trim()),
            notes: notes.isEmpty ? null : notes,
            performedAt: performedAt,
          ),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Log workout', style: context.textTheme.titleLarge),
            gap20,
            PillSelector<WorkoutType>(
              options: WorkoutType.values,
              selected: _type,
              labelOf: (t) => t.label,
              iconOf: (t) => t.icon,
              colorOf: (_) => AppColors.workout,
              onChanged: (t) => setState(() => _type = t),
            ),
            gap20,
            Text('Duration: ${Fmt.minutes(_minutes)}', style: context.textTheme.titleSmall),
            Slider(
              value: _minutes.toDouble(),
              min: 5,
              max: 180,
              divisions: 35,
              label: Fmt.minutes(_minutes),
              activeColor: AppColors.workout,
              onChanged: (v) => setState(() => _minutes = v.round()),
            ),
            Row(
              children: [
                Expanded(
                  child: CustomTextField(
                    controller: _calories,
                    hint: 'Calories (optional)',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    prefixIcon: Icons.local_fire_department_outlined,
                  ),
                ),
                gap12,
                Expanded(
                  child: DateSelector(
                    label: 'Day',
                    selected: _day,
                    allowClear: false,
                    lastDate: Dates.today(),
                    onChanged: (d) => setState(() => _day = d ?? Dates.today()),
                  ),
                ),
              ],
            ),
            gap12,
            CustomTextField(controller: _notes, hint: 'Notes (optional)', prefixIcon: Icons.notes_rounded),
            gap24,
            PrimaryButton(
              label: 'Save workout',
              icon: Icons.check_rounded,
              color: AppColors.workout,
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
