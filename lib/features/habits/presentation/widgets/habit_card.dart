import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/icon_registry.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/habit.dart';
import '../habit_providers.dart';

class HabitCard extends ConsumerWidget {
  const HabitCard({super.key, required this.status});

  final HabitDayStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habit = status.habit;
    final color = Color(habit.color);
    final p = context.palette;
    final today = ref.watch(currentDayProvider);
    final useCases = ref.read(habitUseCasesProvider);
    final isBad = habit.kind == HabitKind.bad;
    final scheduledToday = habit.isScheduledOn(today);

    final subtitle = isBad
        ? (status.stats.currentStreak == 1 ? '1 day clean' : '${status.stats.currentStreak} days clean')
        : [
            if (habit.targetCount > 1)
              '${status.completions}/${habit.targetCount}${habit.unit == null ? '' : ' ${habit.unit}'}',
            if (status.stats.currentStreak > 0) '${status.stats.currentStreak} day streak',
            if (!scheduledToday) habit.scheduleLabel,
          ].join(' · ');

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: () => context.push(Routes.habitDetailFor(habit.id)),
      child: Row(
        children: [
          GestureDetector(
            onTap: isBad || !scheduledToday
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    useCases.increment(habit, today);
                  },
            child: ProgressRing(
              progress: status.progress,
              color: isBad ? (status.isDone ? AppColors.success : AppColors.error) : color,
              size: 48,
              strokeWidth: 5,
              child: Icon(IconRegistry.of(habit.icon), color: color, size: 22),
            ),
          ),
          gap12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(habit.name, style: context.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (!isBad && status.stats.currentStreak > 0) ...[
                        const Icon(Icons.local_fire_department_rounded, size: 14, color: AppColors.workout),
                        const SizedBox(width: 2),
                      ],
                      Flexible(
                        child: Text(subtitle, style: context.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ],
                gap8,
                _WeekDots(status: status, color: color),
              ],
            ),
          ),
          if (isBad)
            TextButton(
              onPressed: () async {
                HapticFeedback.mediumImpact();
                await useCases.increment(habit, today);
                if (context.mounted) {
                  showAppSnack(context, 'Logged. Tomorrow is a fresh start.',
                      actionLabel: 'Undo', onAction: () => useCases.decrement(habit, today));
                }
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Slipped'),
            )
          else if (scheduledToday)
            GestureDetector(
              onLongPress: () {
                HapticFeedback.selectionClick();
                useCases.decrement(habit, today);
              },
              child: IconButton(
                tooltip: status.isDone ? 'Done (long-press to undo)' : 'Log progress',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  if (status.isDone && habit.targetCount == 1) {
                    useCases.toggleDone(habit, today);
                  } else {
                    useCases.increment(habit, today);
                  }
                },
                icon: AnimatedSwitcher(
                  duration: Motion.fast,
                  child: status.isDone
                      ? const Icon(Icons.check_circle_rounded, key: ValueKey('done'), color: AppColors.success, size: 30)
                      : Icon(Icons.add_circle_outline_rounded, key: const ValueKey('add'), color: p.textSecondary, size: 30),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekDots extends StatelessWidget {
  const _WeekDots({required this.status, required this.color});

  final HabitDayStatus status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final habit = status.habit;
    final now = DateTime.now();
    return Row(
      children: [
        for (var i = 0; i < status.recent.length; i++)
          Builder(builder: (context) {
            final day = DateTime(now.year, now.month, now.day - (status.recent.length - 1 - i));
            final count = status.recent[i];
            final scheduled = habit.isScheduledOn(day);
            final Color fill;
            if (habit.kind == HabitKind.bad) {
              fill = count > 0 ? AppColors.error : AppColors.success.withValues(alpha: 0.7);
            } else if (habit.isDoneWith(count)) {
              fill = color;
            } else if (count > 0) {
              fill = color.withValues(alpha: 0.4);
            } else {
              fill = scheduled ? p.surfaceAlt : Colors.transparent;
            }
            return Container(
              width: 14,
              height: 6,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(3),
                border: scheduled || habit.kind == HabitKind.bad ? null : Border.all(color: p.border),
              ),
            );
          }),
      ],
    );
  }
}
