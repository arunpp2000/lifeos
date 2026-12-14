import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/services/native_bridge.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/app_block_rule.dart';
import 'app_blocker_providers.dart';

class AppBlockerScreen extends ConsumerStatefulWidget {
  const AppBlockerScreen({super.key});

  @override
  ConsumerState<AppBlockerScreen> createState() => _AppBlockerScreenState();
}

class _AppBlockerScreenState extends ConsumerState<AppBlockerScreen> with WidgetsBindingObserver {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clockTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() => _now = DateTime.now());
      ref.invalidate(appBlockerServiceEnabledProvider);
      ref.invalidate(installedAppsProvider);
    }
  }

  Future<void> _pickAppAndEdit() async {
    final existingByPkg = {
      for (final r in ref.read(appBlockRulesProvider)) r.packageName: r,
    };
    final selected = await showAppSheet<InstalledAppInfo>(
      context,
      (sheetContext) => _InstalledAppsPickerSheet(existingPackages: existingByPkg.keys.toSet()),
    );
    if (selected == null || !mounted) return;
    await _openRuleEditor(
      app: selected,
      existing: existingByPkg[selected.packageName],
    );
  }

  Future<void> _openRuleEditor({
    InstalledAppInfo? app,
    AppBlockRule? existing,
  }) async {
    final pkg = existing?.packageName ?? app?.packageName ?? '';
    final name = existing?.appName ?? app?.appName ?? pkg;
    if (pkg.isEmpty) return;

    await showAppSheet<void>(
      context,
      (sheetContext) => _RuleEditorSheet(
        packageName: pkg,
        appName: name,
        iconBytes: app?.iconBytes,
        existing: existing,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bridge = ref.watch(nativeBridgeProvider);
    final rules = ref.watch(appBlockRulesProvider);
    final installedAsync = ref.watch(installedAppsProvider);
    final appsByPkg = {
      for (final a in installedAsync.dataOrNull ?? const <InstalledAppInfo>[]) a.packageName: a,
    };
    final blockedNowCount = rules.where((r) => r.isBlockedAt(_now)).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('App blocker'),
        actions: [
          if (bridge.isSupported)
            IconButton(
              tooltip: 'Refresh installed apps',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () {
                ref.invalidate(installedAppsProvider);
                ref.invalidate(appBlockerServiceEnabledProvider);
              },
            ),
          gap8,
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: bridge.isSupported ? _pickAppAndEdit : null,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add app'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
        children: [
          if (!bridge.isSupported)
            AppCard(
              child: Row(
                children: [
                  const IconBadge(icon: Icons.android_rounded, color: AppColors.warning, size: 40),
                  gap16,
                  Expanded(
                    child: Text(
                      'App blocking works on Android devices. Open LifeOS on Android to list and block installed apps.',
                      style: context.textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
                    ),
                  ),
                ],
              ),
            )
          else
            const _ServiceStatusCard(),
          gap20,
          Row(
            children: [
              Expanded(
                child: SectionHeader(
                  title: rules.isEmpty ? 'Schedules' : 'Scheduled apps (${rules.length})',
                ),
              ),
              if (blockedNowCount > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      '$blockedNowCount blocked now',
                      style: context.textTheme.labelSmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (rules.isEmpty)
            EmptyStateWidget(
              icon: Icons.app_blocking_rounded,
              title: 'No app schedules yet',
              message: 'Pick any app like Instagram and choose the hours and days you allow yourself to open it.',
              actionLabel: bridge.isSupported ? 'Choose an app' : null,
              onAction: bridge.isSupported ? _pickAppAndEdit : null,
            )
          else
            for (final rule in rules) ...[
              _RuleCard(
                rule: rule,
                appInfo: appsByPkg[rule.packageName],
                now: _now,
                onTap: () => _openRuleEditor(app: appsByPkg[rule.packageName], existing: rule),
                onToggle: (v) => ref.read(appBlockRulesProvider.notifier).toggleEnabled(rule.id, v),
                onDelete: () async {
                  final ok = await ConfirmationDialog.show(
                    context,
                    title: 'Remove schedule?',
                    message: '${rule.appName} will no longer be restricted.',
                    confirmLabel: 'Remove',
                    destructive: true,
                  );
                  if (ok) {
                    await ref.read(appBlockRulesProvider.notifier).delete(rule.id);
                  }
                },
              ),
              gap12,
            ],
        ],
      ),
    );
  }
}

class _ServiceStatusCard extends ConsumerWidget {
  const _ServiceStatusCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabledAsync = ref.watch(appBlockerServiceEnabledProvider);
    final repo = ref.read(appBlockerRepositoryProvider);
    final enabled = enabledAsync.dataOrNull ?? false;

    if (enabledAsync.isLoading && !enabledAsync.hasValue) {
      return const AppCard(child: LoadingWidget(compact: true));
    }

    if (enabled) {
      return AppCard(
        child: Row(
          children: [
            const IconBadge(icon: Icons.verified_user_rounded, color: AppColors.success, size: 42),
            gap16,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('App Blocker is active', style: context.textTheme.titleMedium),
                  gap4,
                  Text(
                    'Restricted apps are automatically blocked outside their allowed hours.',
                    style: context.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(icon: Icons.shield_outlined, color: AppColors.warning, size: 42),
              gap16,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Enable App Blocker service', style: context.textTheme.titleMedium),
                    gap4,
                    Text(
                      'Turn on "LifeOS App Blocker" in Accessibility settings so LifeOS can block restricted apps when opened.',
                      style: context.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          gap16,
          PrimaryButton(
            label: 'Open Accessibility settings',
            icon: Icons.settings_accessibility_rounded,
            color: AppColors.warning,
            onPressed: repo.openAccessibilitySettings,
          ),
        ],
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.rule,
    required this.appInfo,
    required this.now,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  final AppBlockRule rule;
  final InstalledAppInfo? appInfo;
  final DateTime now;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final blockedNow = rule.isBlockedAt(now);
    final statusColor = !rule.enabled
        ? context.palette.textTertiary
        : blockedNow
            ? AppColors.error
            : AppColors.success;
    final statusLabel = !rule.enabled
        ? 'Paused'
        : blockedNow
            ? 'Blocked now'
            : 'Allowed now';

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(
        children: [
          _AppIcon(iconBytes: appInfo?.iconBytes, fallbackColor: statusColor),
          gap12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        rule.appName,
                        style: context.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    gap8,
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        statusLabel,
                        style: context.textTheme.labelSmall?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                gap4,
                Text(
                  rule.summaryLabel,
                  style: context.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Switch(value: rule.enabled, onChanged: onToggle),
          IconButton(
            tooltip: 'Remove',
            icon: Icon(Icons.delete_outline_rounded, size: 20, color: context.palette.textTertiary),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _InstalledAppsPickerSheet extends ConsumerStatefulWidget {
  const _InstalledAppsPickerSheet({required this.existingPackages});

  final Set<String> existingPackages;

  @override
  ConsumerState<_InstalledAppsPickerSheet> createState() => _InstalledAppsPickerSheetState();
}

class _InstalledAppsPickerSheetState extends ConsumerState<_InstalledAppsPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appsAsync = ref.watch(installedAppsProvider);
    final height = MediaQuery.sizeOf(context).height * 0.78;

    return SafeArea(
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Select an app', style: context.textTheme.titleLarge),
              gap4,
              Text(
                'Choose any installed app to set its allowed hours and days.',
                style: context.textTheme.bodySmall,
              ),
              gap16,
              CustomTextField(
                controller: _searchController,
                hint: 'Search apps (e.g. Instagram, YouTube)',
                prefixIcon: Icons.search_rounded,
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                suffix: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              gap12,
              Expanded(
                child: appsAsync.when(
                  loading: () => const LoadingWidget(),
                  error: (e, _) => Center(
                    child: Text('Could not load apps: $e', style: context.textTheme.bodySmall),
                  ),
                  data: (apps) {
                    final filtered = _query.isEmpty
                        ? apps
                        : apps
                            .where(
                              (a) =>
                                  a.appName.toLowerCase().contains(_query) ||
                                  a.packageName.toLowerCase().contains(_query),
                            )
                            .toList();

                    if (filtered.isEmpty) {
                      return const EmptyStateWidget(
                        icon: Icons.search_off_rounded,
                        title: 'No matching apps',
                        message: 'Try a different app name.',
                      );
                    }

                    return ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => gap8,
                      itemBuilder: (context, index) {
                        final app = filtered[index];
                        final hasRule = widget.existingPackages.contains(app.packageName);
                        return AppCard(
                          onTap: () => Navigator.of(context).pop(app),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            children: [
                              _AppIcon(iconBytes: app.iconBytes, fallbackColor: AppColors.primary),
                              gap12,
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(app.appName, style: context.textTheme.titleSmall),
                                    Text(
                                      app.packageName,
                                      style: context.textTheme.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              if (hasRule)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                  child: Text(
                                    'Scheduled',
                                    style: context.textTheme.labelSmall?.copyWith(color: AppColors.primary),
                                  ),
                                )
                              else
                                Icon(Icons.chevron_right_rounded, color: context.palette.textTertiary),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleEditorSheet extends ConsumerStatefulWidget {
  const _RuleEditorSheet({
    required this.packageName,
    required this.appName,
    this.iconBytes,
    this.existing,
  });

  final String packageName;
  final String appName;
  final Uint8List? iconBytes;
  final AppBlockRule? existing;

  @override
  ConsumerState<_RuleEditorSheet> createState() => _RuleEditorSheetState();
}

class _RuleEditorSheetState extends ConsumerState<_RuleEditorSheet> {
  late AppBlockMode _mode;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late int _weekdays;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _mode = e?.mode ?? AppBlockMode.allowOnlyInWindow;
    _start = e?.startTime ?? const TimeOfDay(hour: 18, minute: 0);
    _end = e?.endTime ?? const TimeOfDay(hour: 20, minute: 0);
    _weekdays = e?.weekdays ?? AppBlockRule.everyDayMask;
  }

  Future<void> _save() async {
    if (_weekdays == 0) {
      showAppSnack(context, 'Select at least one day');
      return;
    }
    setState(() => _saving = true);
    final rule = AppBlockRule(
      id: widget.existing?.id ?? Ids.newId(),
      packageName: widget.packageName,
      appName: widget.appName,
      startMinutes: _start.hour * 60 + _start.minute,
      endMinutes: _end.hour * 60 + _end.minute,
      weekdays: _weekdays,
      mode: _mode,
      enabled: widget.existing?.enabled ?? true,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
    );
    await ref.read(appBlockRulesProvider.notifier).upsert(rule);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final previewRule = AppBlockRule(
      id: 'preview',
      packageName: widget.packageName,
      appName: widget.appName,
      startMinutes: _start.hour * 60 + _start.minute,
      endMinutes: _end.hour * 60 + _end.minute,
      weekdays: _weekdays,
      mode: _mode,
      createdAt: DateTime.now(),
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _AppIcon(iconBytes: widget.iconBytes, fallbackColor: AppColors.error),
                gap12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.appName, style: context.textTheme.titleLarge),
                      Text(widget.packageName, style: context.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            gap20,
            const FieldLabel('Rule behavior'),
            PillSelector<AppBlockMode>(
              options: AppBlockMode.values,
              selected: _mode,
              labelOf: (m) => m.isAllowOnly ? 'Allow only in this time' : 'Block during this time',
              iconOf: (m) => m.isAllowOnly ? Icons.lock_clock_rounded : Icons.block_rounded,
              colorOf: (m) => m.isAllowOnly ? AppColors.primary : AppColors.error,
              onChanged: (m) => setState(() => _mode = m),
            ),
            gap8,
            Text(
              _mode.isAllowOnly
                  ? '${widget.appName} can ONLY be opened between ${previewRule.timeRangeLabel} (${previewRule.scheduleLabel}). Outside those hours, it is blocked.'
                  : '${widget.appName} will be BLOCKED between ${previewRule.timeRangeLabel} (${previewRule.scheduleLabel}).',
              style: context.textTheme.bodySmall?.copyWith(color: p.textSecondary),
            ),
            gap20,
            const FieldLabel('Time window'),
            Row(
              children: [
                Expanded(
                  child: TimeSelector(
                    label: 'Start time',
                    selected: _start,
                    allowClear: false,
                    onChanged: (t) {
                      if (t != null) setState(() => _start = t);
                    },
                  ),
                ),
                gap12,
                Expanded(
                  child: TimeSelector(
                    label: 'End time',
                    selected: _end,
                    allowClear: false,
                    onChanged: (t) {
                      if (t != null) setState(() => _end = t);
                    },
                  ),
                ),
              ],
            ),
            gap20,
            const FieldLabel('Days'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Pill(
                  label: 'Every day',
                  selected: _weekdays == AppBlockRule.everyDayMask,
                  onTap: () => setState(() => _weekdays = AppBlockRule.everyDayMask),
                ),
                Pill(
                  label: 'Weekdays',
                  selected: _weekdays == AppBlockRule.weekdaysMask,
                  onTap: () => setState(() => _weekdays = AppBlockRule.weekdaysMask),
                ),
                Pill(
                  label: 'Weekends',
                  selected: _weekdays == AppBlockRule.weekendsMask,
                  onTap: () => setState(() => _weekdays = AppBlockRule.weekendsMask),
                ),
              ],
            ),
            gap12,
            _WeekdayCircles(
              mask: _weekdays,
              onChanged: (m) => setState(() => _weekdays = m),
            ),
            gap24,
            PrimaryButton(
              label: widget.existing == null ? 'Save app rule' : 'Update app rule',
              icon: Icons.check_rounded,
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekdayCircles extends StatelessWidget {
  const _WeekdayCircles({required this.mask, required this.onChanged});

  final int mask;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final p = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Builder(builder: (context) {
            final on = (mask & (1 << i)) != 0;
            return GestureDetector(
              onTap: () => onChanged(mask ^ (1 << i)),
              child: AnimatedContainer(
                duration: Motion.fast,
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? AppColors.primary : p.surfaceAlt,
                  border: Border.all(color: on ? AppColors.primary : p.border),
                ),
                child: Text(
                  letters[i],
                  style: context.textTheme.labelLarge?.copyWith(color: on ? Colors.white : p.textSecondary),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.iconBytes, required this.fallbackColor});

  final Uint8List? iconBytes;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    final bytes = iconBytes;
    if (bytes != null && bytes.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          bytes,
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }
    return IconBadge(icon: Icons.apps_rounded, color: fallbackColor, size: 42);
  }
}
