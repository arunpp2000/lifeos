import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../app_blocker/presentation/app_blocker_providers.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/task_providers.dart';
import '../domain/focus_session.dart';
import 'focus_providers.dart';
import 'focus_timer_controller.dart';

class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key});

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(focusTimerProvider.notifier).tick();
      ref.invalidate(screenTimeProvider);
    }
  }

  Future<void> _pickTask() async {
    final tasks = (ref.read(todayTasksProvider).dataOrNull ?? const <Task>[])
        .where((t) => !t.isCompleted)
        .toList();
    final controller = ref.read(focusTimerProvider.notifier);
    await showAppSheet<void>(
      context,
      (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text('What are you focusing on?', style: context.textTheme.titleLarge),
            gap16,
            NotificationTile(
              icon: Icons.bolt_rounded,
              title: 'General focus',
              subtitle: 'No specific task',
              accent: AppColors.focus,
              onTap: () {
                controller.setTask(null, 'Focus');
                Navigator.of(context).pop();
              },
            ),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text('No open tasks for today.', style: context.textTheme.bodySmall),
              ),
            for (final t in tasks)
              NotificationTile(
                icon: Icons.check_circle_outline_rounded,
                title: t.title,
                subtitle: t.estimatedMinutes == null ? null : 'Estimated ${Fmt.minutes(t.estimatedMinutes!)}',
                accent: AppColors.priority[t.priority.index],
                onTap: () {
                  controller.setTask(t.id, t.title);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timer = ref.watch(focusTimerProvider);
    final controller = ref.read(focusTimerProvider.notifier);
    final settings = ref.watch(settingsProvider);
    final todayMinutes = ref.watch(todayFocusMinutesProvider);
    final sessions = ref.watch(todayFocusSessionsProvider).dataOrNull ?? const <FocusSession>[];
    final accent = timer.phase == FocusPhase.onBreak ? AppColors.success : AppColors.focus;

    final phaseLabel = switch (timer.phase) {
      FocusPhase.idle => 'Ready',
      FocusPhase.focusing => 'Focusing',
      FocusPhase.paused => 'Paused',
      FocusPhase.onBreak => timer.isLongBreak ? 'Long break' : 'Break',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Focus')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          AnimatedOpacity(
            duration: Motion.fast,
            opacity: timer.isActive ? 0.4 : 1,
            child: IgnorePointer(
              ignoring: timer.isActive,
              child: PillSelector<FocusMode>(
                options: FocusMode.values,
                selected: timer.mode,
                labelOf: (m) => switch (m) {
                  FocusMode.pomodoro => 'Pomodoro · ${settings.pomodoroMinutes}m',
                  FocusMode.deepWork => 'Deep work · ${settings.deepWorkMinutes}m',
                  FocusMode.custom => 'Custom',
                },
                colorOf: (_) => AppColors.focus,
                onChanged: controller.selectMode,
                scrollable: true,
              ),
            ),
          ),
          gap24,
          Center(
            child: ProgressRing(
              progress: timer.phase == FocusPhase.idle ? 0 : timer.progress,
              color: accent,
              size: 264,
              strokeWidth: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    phaseLabel.toUpperCase(),
                    style: context.textTheme.labelMedium?.copyWith(color: accent, letterSpacing: 1.6),
                  ),
                  gap8,
                  Text(
                    Fmt.clock(timer.remaining.isNegative ? Duration.zero : timer.remaining),
                    style: context.textTheme.displaySmall?.copyWith(
                      fontSize: 56,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  gap8,
                  _RoundDots(completed: timer.completedRounds % 4, accent: accent),
                ],
              ),
            ),
          ),
          gap24,
          AppCard(
            onTap: timer.phase == FocusPhase.onBreak ? null : _pickTask,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                const IconBadge(icon: Icons.track_changes_rounded, color: AppColors.focus, size: 34),
                gap12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Working on', style: context.textTheme.labelSmall),
                      const SizedBox(height: 2),
                      Text(timer.label, style: context.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                Icon(Icons.unfold_more_rounded, color: context.palette.textTertiary),
              ],
            ),
          ),
          if (timer.mode == FocusMode.custom && !timer.isActive) ...[
            gap16,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Duration: ${Fmt.minutes(timer.customMinutes)}', style: context.textTheme.titleSmall),
                  Slider(
                    value: timer.customMinutes.toDouble(),
                    min: 5,
                    max: 180,
                    divisions: 35,
                    label: Fmt.minutes(timer.customMinutes),
                    onChanged: (v) => controller.setCustomMinutes(v.round()),
                  ),
                ],
              ),
            ),
          ],
          gap20,
          _Controls(timer: timer, controller: controller),
          gap32,
          const SectionHeader(title: 'Today'),
          AppCard(
            child: Row(
              children: [
                ProgressRing(
                  progress: settings.focusGoalMinutes == 0 ? 0 : todayMinutes / settings.focusGoalMinutes,
                  color: AppColors.focus,
                  size: 64,
                  strokeWidth: 7,
                  child: Icon(Icons.bolt_rounded, color: AppColors.focus.withValues(alpha: 0.9)),
                ),
                gap16,
                Expanded(child: StatTile(value: Fmt.minutes(todayMinutes), label: 'of ${Fmt.minutes(settings.focusGoalMinutes)} goal')),
                Expanded(child: StatTile(value: '${sessions.length}', label: sessions.length == 1 ? 'session' : 'sessions')),
              ],
            ),
          ),
          gap16,
          const _DndCard(),
          gap16,
          const _AppBlockerCard(),
          gap16,
          const _ScreenTimeCard(),
          if (sessions.isNotEmpty) ...[
            gap24,
            const SectionHeader(title: 'Sessions today'),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  for (final s in sessions)
                    NotificationTile(
                      dense: true,
                      icon: s.completed ? Icons.check_circle_rounded : Icons.timelapse_rounded,
                      accent: s.completed ? AppColors.success : AppColors.warning,
                      title: s.label,
                      subtitle: '${s.mode.label} · ${Fmt.minutes(s.minutes)}${s.interruptions > 0 ? ' · ${s.interruptions} pause${s.interruptions == 1 ? '' : 's'}' : ''}',
                      time: Fmt.time(s.startedAt),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.timer, required this.controller});

  final FocusTimerState timer;
  final FocusTimerController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: Motion.fast,
      child: switch (timer.phase) {
        FocusPhase.idle => PrimaryButton(
            key: const ValueKey('start'),
            label: 'Start focus',
            icon: Icons.play_arrow_rounded,
            color: AppColors.focus,
            onPressed: controller.start,
          ),
        FocusPhase.focusing => Row(
            key: const ValueKey('running'),
            children: [
              Expanded(child: SecondaryButton(label: 'Stop', icon: Icons.stop_rounded, onPressed: controller.stop)),
              gap12,
              Expanded(
                child: PrimaryButton(
                  label: 'Pause',
                  icon: Icons.pause_rounded,
                  color: AppColors.focus,
                  onPressed: controller.pause,
                ),
              ),
            ],
          ),
        FocusPhase.paused => Row(
            key: const ValueKey('paused'),
            children: [
              Expanded(child: SecondaryButton(label: 'Finish', icon: Icons.stop_rounded, onPressed: controller.stop)),
              gap12,
              Expanded(
                child: PrimaryButton(
                  label: 'Resume',
                  icon: Icons.play_arrow_rounded,
                  color: AppColors.focus,
                  onPressed: controller.resume,
                ),
              ),
            ],
          ),
        FocusPhase.onBreak => SecondaryButton(
            key: const ValueKey('break'),
            label: 'Skip break',
            icon: Icons.skip_next_rounded,
            onPressed: controller.skipBreak,
          ),
      },
    );
  }
}

class _RoundDots extends StatelessWidget {
  const _RoundDots({required this.completed, required this.accent});

  final int completed;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 4; i++)
          AnimatedContainer(
            duration: Motion.medium,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i < completed ? 16 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i < completed ? accent : context.palette.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
      ],
    );
  }
}

class _AppBlockerCard extends ConsumerWidget {
  const _AppBlockerCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bridge = ref.watch(nativeBridgeProvider);
    if (!bridge.isSupported) return const SizedBox.shrink();
    final rules = ref.watch(appBlockRulesProvider);
    final activeCount = rules.where((r) => r.enabled).length;
    return AppCard(
      onTap: () => context.push(Routes.appBlocker),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: [
          const IconBadge(icon: Icons.app_blocking_rounded, color: AppColors.error, size: 34),
          gap12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('App blocker', style: context.textTheme.titleSmall),
                Text(
                  activeCount == 0
                      ? 'Schedule allowed hours for distracting apps'
                      : '$activeCount ${activeCount == 1 ? 'app schedule' : 'app schedules'} active',
                  style: context.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.palette.textTertiary),
        ],
      ),
    );
  }
}

class _DndCard extends ConsumerWidget {
  const _DndCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bridge = ref.watch(nativeBridgeProvider);
    if (!bridge.isSupported) return const SizedBox.shrink();
    final enabled = ref.watch(settingsProvider.select((s) => s.dndDuringFocus));
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          const IconBadge(icon: Icons.do_not_disturb_on_rounded, color: AppColors.violet, size: 34),
          gap12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Silence notifications', style: context.textTheme.titleSmall),
                Text('Turn on Do Not Disturb while focusing', style: context.textTheme.bodySmall),
              ],
            ),
          ),
          Switch(
            value: enabled,
            onChanged: (v) async {
              if (v && !await bridge.hasDndAccess()) {
                if (!context.mounted) return;
                final go = await ConfirmationDialog.show(
                  context,
                  title: 'Allow Do Not Disturb access',
                  message: 'Android needs permission for LifeOS to change Do Not Disturb. '
                      'Enable LifeOS on the next screen, then come back.',
                  confirmLabel: 'Open settings',
                );
                if (go) await bridge.openDndSettings();
                return;
              }
              await ref.read(settingsProvider.notifier).save((s) => s.copyWith(dndDuringFocus: v));
            },
          ),
        ],
      ),
    );
  }
}

class _ScreenTimeCard extends ConsumerWidget {
  const _ScreenTimeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bridge = ref.watch(nativeBridgeProvider);
    if (!bridge.isSupported) return const SizedBox.shrink();
    final report = ref.watch(screenTimeProvider);
    return DashboardCard(
      title: 'Digital wellbeing',
      subtitle: 'Screen time today',
      icon: Icons.phone_android_rounded,
      accent: AppColors.info,
      trailing: IconButton(
        tooltip: 'Refresh',
        icon: const Icon(Icons.refresh_rounded, size: 20),
        onPressed: () => ref.invalidate(screenTimeProvider),
      ),
      child: report.when(
        loading: () => const LoadingWidget(compact: true),
        error: (e, _) => Text('Could not read usage data: $e', style: context.textTheme.bodySmall),
        data: (r) {
          if (!r.granted) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Grant usage access to see how much time you spend in each app.',
                  style: context.textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
                ),
                gap12,
                SecondaryButton(
                  label: 'Grant usage access',
                  icon: Icons.lock_open_rounded,
                  onPressed: bridge.openUsageAccessSettings,
                ),
              ],
            );
          }
          final top = r.apps.take(5).toList();
          final peak = top.isEmpty ? 1 : top.first.minutes;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Fmt.minutes(r.totalMinutes), style: context.textTheme.headlineSmall),
              gap12,
              for (final app in top) ...[
                Row(
                  children: [
                    Expanded(child: Text(app.appName, style: context.textTheme.bodyMedium, overflow: TextOverflow.ellipsis)),
                    Text(Fmt.minutes(app.minutes), style: context.textTheme.labelMedium),
                  ],
                ),
                gap6,
                AnimatedProgressBar(value: app.minutes / peak, color: AppColors.info, height: 6),
                gap12,
              ],
            ],
          );
        },
      ),
    );
  }
}
