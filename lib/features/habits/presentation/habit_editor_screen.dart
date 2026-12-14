import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/icon_registry.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/widgets.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/habit.dart';
import 'habit_providers.dart';

class HabitEditorScreen extends ConsumerStatefulWidget {
  const HabitEditorScreen({super.key, this.habitId});

  final String? habitId;

  @override
  ConsumerState<HabitEditorScreen> createState() => _HabitEditorScreenState();
}

class _HabitEditorScreenState extends ConsumerState<HabitEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _unit = TextEditingController();

  Habit? _original;
  bool _loading = true;
  bool _saving = false;

  HabitKind _kind = HabitKind.good;
  int _weekdays = Habit.everyDayMask;
  int _target = 1;
  Color _color = AppColors.picker[2];
  String _icon = 'star';
  TimeOfDay? _reminder;

  bool get _isEditing => _original != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.habitId;
    if (id != null) {
      final h = await ref.read(habitRepositoryProvider).getHabit(id);
      if (h != null) {
        _original = h;
        _name.text = h.name;
        _description.text = h.description ?? '';
        _unit.text = h.unit ?? '';
        _kind = h.kind;
        _weekdays = h.weekdays;
        _target = h.targetCount;
        _color = Color(h.color);
        _icon = h.icon;
        _reminder = h.reminderMinutes == null
            ? null
            : TimeOfDay(hour: h.reminderMinutes! ~/ 60, minute: h.reminderMinutes! % 60);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_kind == HabitKind.good && _weekdays == 0) {
      showAppSnack(context, 'Pick at least one day');
      return;
    }
    setState(() => _saving = true);
    final description = _description.text.trim();
    final unit = _unit.text.trim();
    final habit = Habit(
      id: _original?.id ?? Ids.newId(),
      name: _name.text.trim(),
      description: description.isEmpty ? null : description,
      kind: _kind,
      weekdays: _kind == HabitKind.bad ? Habit.everyDayMask : _weekdays,
      targetCount: _kind == HabitKind.bad ? 1 : _target,
      unit: unit.isEmpty || _kind == HabitKind.bad ? null : unit,
      color: _color.toARGB32(),
      icon: _icon,
      reminderMinutes: _reminder == null ? null : _reminder!.hour * 60 + _reminder!.minute,
      archived: _original?.archived ?? false,
      sortOrder: _original?.sortOrder ?? 0,
      createdAt: _original?.createdAt ?? Dates.today(),
    );
    if (_reminder != null && ref.read(settingsProvider).notificationsEnabled) {
      await ref.read(notificationServiceProvider).requestPermission();
    }
    await ref.read(habitUseCasesProvider).save(habit);
    if (mounted) context.pop();
  }

  Future<void> _archive() async {
    final h = _original;
    if (h == null) return;
    await ref.read(habitUseCasesProvider).setArchived(h, !h.archived);
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final h = _original;
    if (h == null) return;
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Delete habit?',
      message: 'All history for "${h.name}" will be deleted. Archive it instead to keep your streaks.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(habitUseCasesProvider).delete(h);
    // The detail screen (if open) closes itself when the habit disappears.
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit habit' : 'New habit'),
        actions: [
          if (_isEditing)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'archive' ? _archive() : _delete(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'archive',
                  child: Text(_original!.archived ? 'Unarchive' : 'Archive'),
                ),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          gap8,
        ],
      ),
      body: _loading
          ? const LoadingWidget()
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Center(
                    child: AnimatedContainer(
                      duration: Motion.fast,
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: _color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Icon(IconRegistry.of(_icon), color: _color, size: 38),
                    ),
                  ),
                  gap24,
                  const FieldLabel('Type'),
                  PillSelector<HabitKind>(
                    options: HabitKind.values,
                    selected: _kind,
                    labelOf: (k) => k == HabitKind.good ? 'Build a habit' : 'Break a habit',
                    iconOf: (k) => k == HabitKind.good ? Icons.trending_up_rounded : Icons.block_rounded,
                    colorOf: (k) => k == HabitKind.good ? AppColors.success : AppColors.error,
                    onChanged: (k) => setState(() => _kind = k),
                  ),
                  gap20,
                  CustomTextField(
                    controller: _name,
                    label: 'Name',
                    hint: _kind == HabitKind.good ? 'e.g. Read 20 pages' : 'e.g. No social media after 10pm',
                    autofocus: !_isEditing,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Name your habit' : null,
                  ),
                  gap16,
                  CustomTextField(
                    controller: _description,
                    label: 'Why it matters (optional)',
                    hint: 'Your motivation keeps you going',
                    maxLines: 3,
                    minLines: 1,
                  ),
                  gap24,
                  const FieldLabel('Icon'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final key in IconRegistry.habitChoices)
                        GestureDetector(
                          onTap: () => setState(() => _icon = key),
                          child: AnimatedContainer(
                            duration: Motion.fast,
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: _icon == key ? _color.withValues(alpha: 0.18) : p.surfaceAlt,
                              borderRadius: BorderRadius.circular(Radii.md),
                              border: Border.all(color: _icon == key ? _color : p.border),
                            ),
                            child: Icon(IconRegistry.of(key), color: _icon == key ? _color : p.textSecondary, size: 22),
                          ),
                        ),
                    ],
                  ),
                  gap24,
                  const FieldLabel('Color'),
                  ColorPickerRow(
                    colors: AppColors.picker,
                    selected: _color,
                    onChanged: (c) => setState(() => _color = c),
                  ),
                  if (_kind == HabitKind.good) ...[
                    gap24,
                    const FieldLabel('Schedule'),
                    _WeekdayPicker(mask: _weekdays, onChanged: (m) => setState(() => _weekdays = m), color: _color),
                    gap12,
                    Wrap(
                      spacing: 8,
                      children: [
                        Pill(label: 'Every day', selected: _weekdays == 127, onTap: () => setState(() => _weekdays = 127)),
                        Pill(label: 'Weekdays', selected: _weekdays == 31, onTap: () => setState(() => _weekdays = 31)),
                        Pill(label: 'Weekends', selected: _weekdays == 96, onTap: () => setState(() => _weekdays = 96)),
                      ],
                    ),
                    gap24,
                    const FieldLabel('Daily goal'),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          TintedIconButton(
                            icon: Icons.remove_rounded,
                            onPressed: _target > 1 ? () => setState(() => _target--) : null,
                          ),
                          Expanded(
                            child: Text(
                              '$_target ${_target == 1 ? 'time' : 'times'}',
                              textAlign: TextAlign.center,
                              style: context.textTheme.titleMedium,
                            ),
                          ),
                          TintedIconButton(
                            icon: Icons.add_rounded,
                            onPressed: _target < 50 ? () => setState(() => _target++) : null,
                          ),
                        ],
                      ),
                    ),
                    if (_target > 1) ...[
                      gap12,
                      CustomTextField(controller: _unit, hint: 'Unit (e.g. glasses, pages, km)'),
                    ],
                  ],
                  gap24,
                  const FieldLabel('Reminder'),
                  TimeSelector(
                    label: 'Daily reminder',
                    placeholder: 'No reminder',
                    selected: _reminder,
                    icon: Icons.notifications_none_rounded,
                    onChanged: (t) => setState(() => _reminder = t),
                  ),
                  gap32,
                  PrimaryButton(
                    label: _isEditing ? 'Save changes' : 'Create habit',
                    icon: Icons.check_rounded,
                    isLoading: _saving,
                    onPressed: _save,
                    color: _color,
                  ),
                ],
              ),
            ),
    );
  }
}

class _WeekdayPicker extends StatelessWidget {
  const _WeekdayPicker({required this.mask, required this.onChanged, required this.color});

  final int mask;
  final ValueChanged<int> onChanged;
  final Color color;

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
                  color: on ? color : p.surfaceAlt,
                  border: Border.all(color: on ? color : p.border),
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
