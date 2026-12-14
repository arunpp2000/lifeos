import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/icon_registry.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/habit.dart';
import 'habit_providers.dart';
import 'widgets/habit_card.dart';

class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final statuses = ref.watch(todayHabitStatusesProvider);
    final (done, total) = ref.watch(todayHabitCompletionProvider);
    final today = ref.watch(currentDayProvider);
    final archived = (ref.watch(allHabitsProvider).dataOrNull ?? const <Habit>[])
        .where((h) => h.archived)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Habits'),
        actions: [
          IconButton(
            tooltip: 'New habit',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push(Routes.habitEditor),
          ),
          gap8,
        ],
      ),
      body: AsyncValueView<List<HabitDayStatus>>(
        value: statuses,
        data: (all) {
          if (all.isEmpty && archived.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.auto_awesome_rounded,
              title: 'Build your first habit',
              message: 'Small daily actions compound. Track habits you want to build — or break.',
              actionLabel: 'Create habit',
              accent: AppColors.habits,
              onAction: () => context.push(Routes.habitEditor),
            );
          }
          final good = all.where((s) => s.habit.kind == HabitKind.good).toList();
          final todayGood = good.where((s) => s.habit.isScheduledOn(today)).toList()
            ..sort((a, b) => a.isDone == b.isDone ? 0 : (a.isDone ? 1 : -1));
          final otherGood = good.where((s) => !s.habit.isScheduledOn(today)).toList();
          final bad = all.where((s) => s.habit.kind == HabitKind.bad).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            children: [
              AppCard(
                child: Row(
                  children: [
                    ProgressRing(
                      progress: total == 0 ? 0 : done / total,
                      color: AppColors.habits,
                      size: 72,
                      strokeWidth: 8,
                      child: Text(
                        total == 0 ? '–' : '${(done / total * 100).round()}%',
                        style: context.textTheme.titleSmall,
                      ),
                    ),
                    gap20,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$done of $total done today', style: context.textTheme.titleMedium),
                          gap4,
                          Text(
                            done == total && total > 0
                                ? 'Perfect day. Keep the chain alive.'
                                : 'Tap a ring or + to log progress. Long-press + to undo.',
                            style: context.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (todayGood.isNotEmpty) ...[
                gap8,
                const SectionHeader(title: 'Today'),
                for (final s in todayGood)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: HabitCard(status: s)),
              ],
              if (bad.isNotEmpty) ...[
                gap8,
                const SectionHeader(title: 'Breaking'),
                for (final s in bad)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: HabitCard(status: s)),
              ],
              if (otherGood.isNotEmpty) ...[
                gap8,
                const SectionHeader(title: 'Not scheduled today'),
                for (final s in otherGood)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: HabitCard(status: s)),
              ],
              if (archived.isNotEmpty) ...[
                gap8,
                SectionHeader(
                  title: 'Archived (${archived.length})',
                  actionLabel: _showArchived ? 'Hide' : 'Show',
                  onAction: () => setState(() => _showArchived = !_showArchived),
                ),
                if (_showArchived)
                  for (final h in archived)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        onTap: () => context.push(Routes.habitEditorFor(id: h.id)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            IconBadge(icon: IconRegistry.of(h.icon), color: Color(h.color).withValues(alpha: 0.6)),
                            gap12,
                            Expanded(
                              child: Text(
                                h.name,
                                style: context.textTheme.titleSmall?.copyWith(color: context.palette.textSecondary),
                              ),
                            ),
                            Icon(Icons.unarchive_outlined, color: context.palette.textTertiary, size: 20),
                          ],
                        ),
                      ),
                    ),
              ],
            ],
          );
        },
      ),
    );
  }
}
