import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/domain/reminder_scheduler.dart';
import '../../core/providers/core_providers.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../auth/presentation/auth_providers.dart';
import '../finance/presentation/finance_providers.dart';
import '../focus/presentation/focus_timer_controller.dart';
import '../lock/app_lock.dart';
import '../settings/domain/app_settings.dart';
import '../settings/presentation/settings_controller.dart';
import '../sync/presentation/sync_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const _currencies = ['INR', 'USD', 'EUR', 'GBP', 'JPY', 'AUD', 'CAD', 'SGD', 'AED'];

  Future<void> _editNumber(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required int current,
    required String suffix,
    required AppSettings Function(AppSettings s, int v) apply,
    int min = 1,
    int max = 100000,
  }) async {
    final raw = await showInputDialog(context, title: title, initialValue: '$current', suffix: suffix, numeric: true);
    final v = int.tryParse(raw ?? '');
    if (v == null || v < min || v > max) return;
    await ref.read(settingsProvider.notifier).save((s) => apply(s, v));
    ref.read(focusTimerProvider.notifier).syncWithSettings();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final user = ref.watch(authStateProvider).dataOrNull;
    final authAvailable = ref.watch(authRepositoryProvider).isAvailable;
    final sync = ref.watch(syncControllerProvider);
    final lastSync = ref.watch(lastSyncAtProvider).dataOrNull;
    final money = ref.watch(moneyFormatterProvider);
    final displayName = settings.userName.trim().isNotEmpty
        ? settings.userName.trim()
        : ((user?.displayName?.trim().isNotEmpty ?? false) ? user!.displayName!.trim() : 'You');

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
        children: [
          AppCard(
            onTap: () async {
              final name = await showInputDialog(context, title: 'Your name', initialValue: settings.userName);
              if (name != null) await controller.save((s) => s.copyWith(userName: name));
            },
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [AppColors.primary, AppColors.violet]),
                  ),
                  child: Text(
                    displayName.characters.first.toUpperCase(),
                    style: context.textTheme.titleLarge?.copyWith(color: Colors.white),
                  ),
                ),
                gap16,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName, style: context.textTheme.titleLarge),
                      Text(user?.email ?? 'Local profile · tap to edit name', style: context.textTheme.bodySmall),
                    ],
                  ),
                ),
                Icon(Icons.edit_outlined, size: 20, color: context.palette.textTertiary),
              ],
            ),
          ),

          // ── Account & sync
          const _Header('Account & sync'),
          _Group(children: [
            if (!authAvailable)
              const _Tile(
                icon: Icons.cloud_off_rounded,
                color: AppColors.warning,
                title: 'Local-only mode',
                subtitle: 'Firebase isn’t configured. Your data stays on this device.',
              )
            else if (user == null)
              _Tile(
                icon: Icons.cloud_upload_rounded,
                color: AppColors.primary,
                title: 'Sign in to back up & sync',
                subtitle: 'Keep your data safe across devices',
                onTap: () => context.push(Routes.auth),
              )
            else ...[
              _Tile(
                icon: Icons.sync_rounded,
                color: AppColors.success,
                title: switch (sync.phase) {
                  SyncPhase.syncing => 'Syncing…',
                  SyncPhase.error => 'Sync failed',
                  _ => 'Sync now',
                },
                subtitle: sync.phase == SyncPhase.error
                    ? sync.message
                    : lastSync == null
                        ? 'Never synced'
                        : 'Last synced ${Fmt.relativeDay(lastSync).toLowerCase()} at ${Fmt.time(lastSync)}',
                trailing: sync.phase == SyncPhase.syncing
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : null,
                onTap: () => ref.read(syncControllerProvider.notifier).syncNow(),
              ),
              _Tile(
                icon: Icons.logout_rounded,
                color: AppColors.error,
                title: 'Sign out',
                subtitle: 'Local data stays on this device',
                onTap: () async {
                  final ok = await ConfirmationDialog.show(
                    context,
                    title: 'Sign out?',
                    message: 'Your data stays on this device. Sign in again any time to resume syncing.',
                    confirmLabel: 'Sign out',
                  );
                  if (ok) await ref.read(authRepositoryProvider).signOut();
                },
              ),
            ],
          ]),

          // ── Goals
          const _Header('Daily goals'),
          _Group(children: [
            _Tile(
              icon: Icons.bolt_rounded,
              color: AppColors.focus,
              title: 'Focus',
              value: Fmt.minutes(settings.focusGoalMinutes),
              onTap: () => _editNumber(context, ref,
                  title: 'Daily focus goal',
                  current: settings.focusGoalMinutes,
                  suffix: 'min',
                  apply: (s, v) => s.copyWith(focusGoalMinutes: v),
                  max: 960),
            ),
            _Tile(
              icon: Icons.task_alt_rounded,
              color: AppColors.tasks,
              title: 'Tasks',
              value: '${settings.dailyTaskGoal} per day',
              onTap: () => _editNumber(context, ref,
                  title: 'Daily task goal',
                  current: settings.dailyTaskGoal,
                  suffix: 'tasks',
                  apply: (s, v) => s.copyWith(dailyTaskGoal: v),
                  max: 50),
            ),
            _Tile(
              icon: Icons.water_drop_rounded,
              color: AppColors.water,
              title: 'Water',
              value: Fmt.ml(settings.waterGoalMl),
              onTap: () => _editNumber(context, ref,
                  title: 'Daily water goal',
                  current: settings.waterGoalMl,
                  suffix: 'ml',
                  apply: (s, v) => s.copyWith(waterGoalMl: v),
                  min: 250,
                  max: 8000),
            ),
            _Tile(
              icon: Icons.fitness_center_rounded,
              color: AppColors.workout,
              title: 'Workout',
              value: Fmt.minutes(settings.workoutGoalMinutes),
              onTap: () => _editNumber(context, ref,
                  title: 'Daily workout goal',
                  current: settings.workoutGoalMinutes,
                  suffix: 'min',
                  apply: (s, v) => s.copyWith(workoutGoalMinutes: v),
                  max: 600),
            ),
          ]),

          // ── Money
          const _Header('Money'),
          _Group(children: [
            _Tile(
              icon: Icons.currency_exchange_rounded,
              color: AppColors.finance,
              title: 'Currency',
              value: '${settings.currencyCode} (${money.symbol})',
              onTap: () => showAppSheet<void>(
                context,
                (sheetContext) => SafeArea(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    children: [
                      for (final c in {settings.currencyCode, ..._currencies})
                        ListTile(
                          title: Text(c),
                          trailing: c == settings.currencyCode
                              ? const Icon(Icons.check_rounded, color: AppColors.primary)
                              : null,
                          onTap: () {
                            controller.save((s) => s.copyWith(currencyCode: c));
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
            _Tile(
              icon: Icons.savings_rounded,
              color: AppColors.finance,
              title: 'Monthly budget',
              value: settings.monthlyBudgetMinor == 0 ? 'Not set' : money.format(settings.monthlyBudgetMinor),
              onTap: () => context.push(Routes.finance),
            ),
          ]),

          // ── Focus
          const _Header('Focus timer'),
          _Group(children: [
            _Tile(
              icon: Icons.timer_rounded,
              color: AppColors.focus,
              title: 'Pomodoro length',
              value: Fmt.minutes(settings.pomodoroMinutes),
              onTap: () => _editNumber(context, ref,
                  title: 'Pomodoro length',
                  current: settings.pomodoroMinutes,
                  suffix: 'min',
                  apply: (s, v) => s.copyWith(pomodoroMinutes: v),
                  max: 120),
            ),
            _Tile(
              icon: Icons.self_improvement_rounded,
              color: AppColors.focus,
              title: 'Deep work length',
              value: Fmt.minutes(settings.deepWorkMinutes),
              onTap: () => _editNumber(context, ref,
                  title: 'Deep work length',
                  current: settings.deepWorkMinutes,
                  suffix: 'min',
                  apply: (s, v) => s.copyWith(deepWorkMinutes: v),
                  max: 240),
            ),
            _Tile(
              icon: Icons.coffee_rounded,
              color: AppColors.success,
              title: 'Short break',
              value: Fmt.minutes(settings.shortBreakMinutes),
              onTap: () => _editNumber(context, ref,
                  title: 'Short break',
                  current: settings.shortBreakMinutes,
                  suffix: 'min',
                  apply: (s, v) => s.copyWith(shortBreakMinutes: v),
                  max: 60),
            ),
            _Tile(
              icon: Icons.weekend_rounded,
              color: AppColors.success,
              title: 'Long break (every 4 rounds)',
              value: Fmt.minutes(settings.longBreakMinutes),
              onTap: () => _editNumber(context, ref,
                  title: 'Long break',
                  current: settings.longBreakMinutes,
                  suffix: 'min',
                  apply: (s, v) => s.copyWith(longBreakMinutes: v),
                  max: 90),
            ),
          ]),

          // ── Appearance
          const _Header('Appearance'),
          _Group(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: PillSelector<AppThemeMode>(
                options: AppThemeMode.values,
                selected: settings.themeMode,
                labelOf: (m) => switch (m) {
                  AppThemeMode.system => 'System',
                  AppThemeMode.dark => 'Dark',
                  AppThemeMode.light => 'Light',
                },
                iconOf: (m) => switch (m) {
                  AppThemeMode.system => Icons.brightness_auto_rounded,
                  AppThemeMode.dark => Icons.dark_mode_rounded,
                  AppThemeMode.light => Icons.light_mode_rounded,
                },
                onChanged: (m) => controller.save((s) => s.copyWith(themeMode: m)),
              ),
            ),
            _Tile(
              icon: Icons.dashboard_customize_rounded,
              color: AppColors.primary,
              title: 'Customize dashboard',
              onTap: () => context.push(Routes.dashboardSettings),
            ),
          ]),

          // ── Notifications
          const _Header('Notifications'),
          _Group(children: [
            _SwitchTile(
              icon: Icons.notifications_active_rounded,
              color: AppColors.medicine,
              title: 'Reminders',
              subtitle: 'Tasks, habits, medicine and focus',
              value: settings.notificationsEnabled,
              onChanged: (v) async {
                if (v) await ref.read(notificationServiceProvider).requestPermission();
                await controller.save((s) => s.copyWith(notificationsEnabled: v));
              },
            ),
            _SwitchTile(
              icon: Icons.nightlight_round,
              color: AppColors.violet,
              title: 'Evening review',
              subtitle: 'A summary of your day around 9 pm',
              value: settings.dailyReviewEnabled,
              onChanged: (v) => controller.save((s) => s.copyWith(dailyReviewEnabled: v)),
            ),
            _Tile(
              icon: Icons.notification_add_rounded,
              color: AppColors.info,
              title: 'Send a test notification',
              onTap: () async {
                await ref.read(notificationServiceProvider).requestPermission();
                await ref.read(reminderSchedulerProvider).showNow(
                      id: 1,
                      title: 'LifeOS',
                      body: 'Notifications are working 🎉',
                      channel: ReminderChannel.summary,
                    );
              },
            ),
          ]),

          // ── Security
          const _Header('Security'),
          _Group(children: [
            _SwitchTile(
              icon: Icons.lock_rounded,
              color: AppColors.primary,
              title: 'App lock',
              subtitle: 'Require a PIN when opening LifeOS',
              value: settings.appLockEnabled,
              onChanged: (v) async {
                if (v) {
                  final saved = await showPinSetup(context, ref);
                  if (!saved) return;
                } else {
                  await ref.read(secureStorageProvider).clearPin();
                }
                await controller.save((s) => s.copyWith(appLockEnabled: v));
              },
            ),
            _Tile(
              icon: Icons.app_blocking_rounded,
              color: AppColors.error,
              title: 'App blocker',
              subtitle: 'Schedule allowed hours for distracting apps',
              onTap: () => context.push(Routes.appBlocker),
            ),
          ]),

          // ── AI
          const _Header('AI assistant'),
          _Group(children: [
            _Tile(
              icon: Icons.link_rounded,
              color: AppColors.assistant,
              title: 'Backend endpoint',
              subtitle: settings.assistantEndpoint.isEmpty
                  ? 'Not configured — see README for deploying the function'
                  : settings.assistantEndpoint,
              onTap: () async {
                final url = await showInputDialog(
                  context,
                  title: 'Assistant endpoint',
                  hint: 'https://<region>-<project>.cloudfunctions.net/assistant',
                  initialValue: settings.assistantEndpoint,
                );
                if (url == null) return;
                final valid = url.isEmpty || (Uri.tryParse(url)?.scheme == 'https');
                if (!valid) {
                  if (context.mounted) showAppSnack(context, 'Use an https:// URL');
                  return;
                }
                await controller.save((s) => s.copyWith(assistantEndpoint: url));
              },
            ),
            _Tile(
              icon: Icons.auto_awesome_rounded,
              color: AppColors.assistant,
              title: 'Open assistant',
              onTap: () => context.push(Routes.assistant),
            ),
          ]),

          // ── Data
          const _Header('Data'),
          _Group(children: [
            _Tile(
              icon: Icons.delete_forever_rounded,
              color: AppColors.error,
              title: 'Erase all local data',
              subtitle: 'Deletes everything on this device',
              onTap: () async {
                final ok = await ConfirmationDialog.show(
                  context,
                  title: 'Erase all data?',
                  message: 'Tasks, habits, health, medicine and finance records on this device will be deleted. '
                      'Synced cloud data is not affected. This can’t be undone.',
                  confirmLabel: 'Erase',
                  destructive: true,
                );
                if (!ok) return;
                await ref.read(notificationServiceProvider).cancelAll();
                await ref.read(databaseProvider).wipe();
                await controller.save((s) => s);
                if (context.mounted) showAppSnack(context, 'Local data erased');
              },
            ),
          ]),
          gap24,
          Center(child: Text('LifeOS 1.0.0', style: context.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 28, 4, 10),
      child: Text(title.toUpperCase(), style: context.textTheme.labelSmall),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(indent: 64, height: 1, color: context.palette.border),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            IconBadge(icon: icon, color: color, size: 34),
            gap16,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.textTheme.titleSmall),
                  if (subtitle != null)
                    Text(subtitle!, style: context.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (value != null) ...[
              gap8,
              Text(value!, style: context.textTheme.labelLarge?.copyWith(color: p.textSecondary)),
            ],
            if (trailing != null) ...[gap8, trailing!],
            if (onTap != null && trailing == null) ...[
              gap4,
              Icon(Icons.chevron_right_rounded, color: p.textTertiary, size: 20),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          IconBadge(icon: icon, color: color, size: 34),
          gap16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.textTheme.titleSmall),
                if (subtitle != null) Text(subtitle!, style: context.textTheme.bodySmall),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
