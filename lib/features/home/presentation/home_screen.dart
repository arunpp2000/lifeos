import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../finance/presentation/finance_screen.dart';
import '../../focus/presentation/focus_timer_controller.dart';
import '../../health/presentation/health_providers.dart';
import '../../health/presentation/health_screen.dart';
import '../../settings/presentation/settings_controller.dart';
import 'dashboard_sections.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final today = ref.watch(currentDayProvider);
    final name = settings.firstName;
    final sections = settings.visibleSections;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: 'home-fab',
        tooltip: 'Quick add',
        onPressed: () => showQuickAddSheet(context, ref),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Fmt.dayHeader(today).toUpperCase(),
                            style: context.textTheme.labelSmall,
                          ),
                          gap6,
                          Text(
                            name.isEmpty ? Fmt.greeting() : '${Fmt.greeting()}, $name',
                            style: context.textTheme.headlineMedium,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'AI assistant',
                      onPressed: () => context.push(Routes.assistant),
                      icon: const Icon(Icons.auto_awesome_rounded, color: AppColors.assistant),
                    ),
                    IconButton(
                      tooltip: 'Customize dashboard',
                      onPressed: () => context.push(Routes.dashboardSettings),
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  ],
                ),
              ),
            ),
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
              sliver: SliverToBoxAdapter(child: _ModulesRow()),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
              sliver: SliverList.separated(
                itemCount: sections.length,
                separatorBuilder: (_, __) => gap16,
                itemBuilder: (context, i) => sections[i].build(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Module {
  const _Module(this.label, this.icon, this.color, this.route);

  final String label;
  final IconData icon;
  final Color color;
  final String route;
}

class _ModulesRow extends StatelessWidget {
  const _ModulesRow();

  static const _modules = [
    _Module('Habits', Icons.repeat_rounded, AppColors.habits, Routes.habits),
    _Module('Health', Icons.favorite_rounded, AppColors.health, Routes.health),
    _Module('Medicine', Icons.medication_rounded, AppColors.medicine, Routes.medicine),
    _Module('Money', Icons.account_balance_wallet_rounded, AppColors.finance, Routes.finance),
    _Module('App block', Icons.app_blocking_rounded, AppColors.error, Routes.appBlocker),
    _Module('Diet', Icons.restaurant_rounded, AppColors.diet, Routes.diet),
    _Module('Learning', Icons.school_rounded, AppColors.learning, Routes.learning),
    _Module('Assistant', Icons.auto_awesome_rounded, AppColors.assistant, Routes.assistant),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _modules.length,
        separatorBuilder: (_, __) => gap12,
        itemBuilder: (context, i) {
          final m = _modules[i];
          return InkWell(
            onTap: () => context.push(m.route),
            borderRadius: BorderRadius.circular(Radii.md),
            child: SizedBox(
              width: 68,
              child: Column(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: m.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: m.color.withValues(alpha: 0.25)),
                    ),
                    child: Icon(m.icon, color: m.color),
                  ),
                  gap8,
                  Text(m.label, style: context.textTheme.labelMedium?.copyWith(color: context.palette.textPrimary)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────── Quick add ───────────────────────────

Future<void> showQuickAddSheet(BuildContext context, WidgetRef ref) {
  return showAppSheet<void>(
    context,
    (sheetContext) {
      void close() => Navigator.of(sheetContext).pop();
      final actions = <(String, IconData, Color, VoidCallback)>[
        ('Task', Icons.add_task_rounded, AppColors.tasks, () {
          close();
          context.push(Routes.taskEditor);
        }),
        ('Expense', Icons.receipt_long_rounded, AppColors.finance, () {
          close();
          showTransactionSheet(context);
        }),
        ('Habit', Icons.repeat_rounded, AppColors.habits, () {
          close();
          context.push(Routes.habitEditor);
        }),
        ('Water', Icons.water_drop_rounded, AppColors.water, () {
          HapticFeedback.lightImpact();
          ref.read(healthRepositoryProvider).addWater(250);
          close();
          showAppSnack(context, '+250 ml water logged');
        }),
        ('Medicine', Icons.medication_rounded, AppColors.medicine, () {
          close();
          context.push(Routes.medicineEditor);
        }),
        ('Workout', Icons.fitness_center_rounded, AppColors.workout, () {
          close();
          showWorkoutSheet(context);
        }),
        ('Focus', Icons.bolt_rounded, AppColors.focus, () {
          close();
          final timer = ref.read(focusTimerProvider);
          if (!timer.isActive) ref.read(focusTimerProvider.notifier).start();
          context.go(Routes.focus);
        }),
      ];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Quick add', style: sheetContext.textTheme.titleLarge),
              gap20,
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16,
                crossAxisSpacing: 12,
                childAspectRatio: 0.82,
                children: [
                  for (final (label, icon, color, onTap) in actions)
                    InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(Radii.md),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconBadge(icon: icon, color: color, size: 54),
                          gap8,
                          Text(label, style: sheetContext.textTheme.labelMedium?.copyWith(color: sheetContext.palette.textPrimary)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
