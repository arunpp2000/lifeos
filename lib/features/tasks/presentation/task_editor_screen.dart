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
import '../domain/task.dart';
import 'task_providers.dart';

enum _ReminderOption {
  none('None'),
  atStart('At start'),
  before10('10 min before'),
  before30('30 min before'),
  before60('1 hour before'),
  custom('Pick a time');

  const _ReminderOption(this.label);
  final String label;

  Duration? get offset => switch (this) {
        _ReminderOption.atStart => Duration.zero,
        _ReminderOption.before10 => const Duration(minutes: 10),
        _ReminderOption.before30 => const Duration(minutes: 30),
        _ReminderOption.before60 => const Duration(hours: 1),
        _ => null,
      };
}

class TaskEditorScreen extends ConsumerStatefulWidget {
  const TaskEditorScreen({super.key, this.taskId, this.initialDate});

  final String? taskId;
  final DateTime? initialDate;

  @override
  ConsumerState<TaskEditorScreen> createState() => _TaskEditorScreenState();
}

class _TaskEditorScreenState extends ConsumerState<TaskEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _subtaskInput = TextEditingController();

  Task? _original;
  bool _loading = true;
  bool _saving = false;

  TaskPriority _priority = TaskPriority.medium;
  String? _categoryId;
  DateTime? _dueDate;
  TimeOfDay? _start;
  TimeOfDay? _end;
  Recurrence _recurrence = Recurrence.none;
  _ReminderOption _reminder = _ReminderOption.none;
  TimeOfDay? _customReminder;
  int? _estimate;
  List<Subtask> _subtasks = [];

  bool get _isEditing => _original != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.taskId;
    if (id != null) {
      final task = await ref.read(taskRepositoryProvider).getTask(id);
      if (task != null) _apply(task);
    } else {
      _dueDate = widget.initialDate ?? Dates.today();
    }
    if (mounted) setState(() => _loading = false);
  }

  void _apply(Task t) {
    _original = t;
    _title.text = t.title;
    _notes.text = t.notes ?? '';
    _priority = t.priority;
    _categoryId = t.categoryId;
    _dueDate = t.dueDate;
    _start = t.startTime == null ? null : TimeOfDay.fromDateTime(t.startTime!);
    _end = t.endTime == null ? null : TimeOfDay.fromDateTime(t.endTime!);
    _recurrence = t.recurrence;
    _estimate = t.estimatedMinutes;
    _subtasks = [...t.subtasks];
    final r = t.reminderAt;
    if (r == null) {
      _reminder = _ReminderOption.none;
    } else if (t.startTime != null) {
      final diff = t.startTime!.difference(r);
      _reminder = _ReminderOption.values.firstWhere(
        (o) => o.offset == diff,
        orElse: () => _ReminderOption.custom,
      );
      if (_reminder == _ReminderOption.custom) _customReminder = TimeOfDay.fromDateTime(r);
    } else {
      _reminder = _ReminderOption.custom;
      _customReminder = TimeOfDay.fromDateTime(r);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _subtaskInput.dispose();
    super.dispose();
  }

  DateTime? _combine(DateTime? day, TimeOfDay? time) {
    if (time == null) return null;
    final d = day ?? Dates.today();
    return DateTime(d.year, d.month, d.day, time.hour, time.minute);
  }

  DateTime? _computeReminder() {
    final start = _combine(_dueDate, _start);
    final offset = _reminder.offset;
    if (_reminder == _ReminderOption.none) return null;
    if (offset != null) {
      // Offset reminders only make sense relative to a start time.
      return start?.subtract(offset);
    }
    return _combine(_dueDate, _customReminder ?? const TimeOfDay(hour: 9, minute: 0));
  }

  void _addSubtask() {
    final text = _subtaskInput.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _subtasks.add(Subtask(
        id: Ids.newId(),
        taskId: _original?.id ?? '',
        title: text,
        sortOrder: _subtasks.length,
      ));
      _subtaskInput.clear();
    });
  }

  Future<void> _createCategory() async {
    final name = await showInputDialog(context, title: 'New category', hint: 'e.g. Side project');
    if (name == null || name.isEmpty) return;
    final existing = ref.read(taskCategoriesProvider).dataOrNull ?? const <TaskCategory>[];
    final category = TaskCategory(
      id: Ids.newId(),
      name: name,
      color: AppColors.picker[existing.length % AppColors.picker.length].toARGB32(),
      icon: IconRegistry.categoryChoices[existing.length % IconRegistry.categoryChoices.length],
      sortOrder: existing.length,
    );
    await ref.read(taskRepositoryProvider).saveCategory(category);
    if (mounted) setState(() => _categoryId = category.id);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final startAt = _combine(_dueDate, _start);
    final endAt = _combine(_dueDate, _end);
    if (startAt != null && endAt != null && !endAt.isAfter(startAt)) {
      showAppSnack(context, 'End time must be after the start time');
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now();
    final reminderAt = _computeReminder();
    final dueDate = _dueDate ?? (startAt != null ? Dates.dateOnly(startAt) : null);
    final notes = _notes.text.trim();
    final task = Task(
      id: _original?.id ?? Ids.newId(),
      title: _title.text.trim(),
      notes: notes.isEmpty ? null : notes,
      categoryId: _categoryId,
      priority: _priority,
      isCompleted: _original?.isCompleted ?? false,
      completedAt: _original?.completedAt,
      dueDate: dueDate,
      startTime: startAt,
      endTime: endAt,
      recurrence: _recurrence,
      reminderAt: reminderAt,
      estimatedMinutes: _estimate,
      sortOrder: _original?.sortOrder ?? 0,
      createdAt: _original?.createdAt ?? now,
      updatedAt: now,
      subtasks: [
        for (var i = 0; i < _subtasks.length; i++) _subtasks[i].copyWith(sortOrder: i),
      ],
    );

    if (reminderAt != null && ref.read(settingsProvider).notificationsEnabled) {
      await ref.read(notificationServiceProvider).requestPermission();
    }
    await ref.read(taskUseCasesProvider).save(task);
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final original = _original;
    if (original == null) return;
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Delete task?',
      message: 'This task and its subtasks will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(taskUseCasesProvider).delete(original);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(taskCategoriesProvider).dataOrNull ?? const <TaskCategory>[];
    final p = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit task' : 'New task'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _delete,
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
                  CustomTextField(
                    controller: _title,
                    hint: 'What needs to be done?',
                    autofocus: !_isEditing,
                    textInputAction: TextInputAction.next,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Give the task a title' : null,
                  ),
                  gap12,
                  CustomTextField(
                    controller: _notes,
                    hint: 'Notes',
                    maxLines: 4,
                    minLines: 2,
                    prefixIcon: Icons.notes_rounded,
                  ),
                  gap24,
                  const FieldLabel('Priority'),
                  PillSelector<TaskPriority>(
                    options: TaskPriority.values,
                    selected: _priority,
                    labelOf: (p) => p.label,
                    colorOf: (p) => AppColors.priority[p.index],
                    iconOf: (_) => Icons.flag_rounded,
                    onChanged: (v) => setState(() => _priority = v),
                  ),
                  gap24,
                  const FieldLabel('Category'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Pill(
                        label: 'None',
                        selected: _categoryId == null,
                        onTap: () => setState(() => _categoryId = null),
                      ),
                      for (final c in categories)
                        Pill(
                          label: c.name,
                          icon: IconRegistry.of(c.icon),
                          color: Color(c.color),
                          selected: _categoryId == c.id,
                          onTap: () => setState(() => _categoryId = c.id),
                        ),
                      Pill(
                        label: 'New',
                        icon: Icons.add_rounded,
                        selected: false,
                        onTap: _createCategory,
                      ),
                    ],
                  ),
                  gap24,
                  const FieldLabel('Schedule'),
                  DateSelector(
                    label: 'Due date',
                    selected: _dueDate,
                    onChanged: (d) => setState(() => _dueDate = d),
                  ),
                  gap12,
                  Row(
                    children: [
                      Expanded(
                        child: TimeSelector(
                          label: 'Start',
                          selected: _start,
                          onChanged: (t) => setState(() {
                            _start = t;
                            if (t != null && _dueDate == null) _dueDate = Dates.today();
                          }),
                        ),
                      ),
                      gap12,
                      Expanded(
                        child: TimeSelector(
                          label: 'End',
                          selected: _end,
                          onChanged: (t) => setState(() => _end = t),
                        ),
                      ),
                    ],
                  ),
                  gap24,
                  const FieldLabel('Repeat'),
                  PillSelector<Recurrence>(
                    options: Recurrence.values,
                    selected: _recurrence,
                    labelOf: (r) => r == Recurrence.none ? 'Never' : r.label,
                    onChanged: (r) => setState(() {
                      _recurrence = r;
                      if (r != Recurrence.none && _dueDate == null) _dueDate = Dates.today();
                    }),
                  ),
                  gap24,
                  const FieldLabel('Reminder'),
                  PillSelector<_ReminderOption>(
                    options: _ReminderOption.values
                        .where((o) => _start != null || o.offset == null)
                        .toList(),
                    selected: _start == null && _reminder.offset != null ? _ReminderOption.none : _reminder,
                    labelOf: (o) => o.label,
                    iconOf: (o) => o == _ReminderOption.none
                        ? Icons.notifications_off_outlined
                        : Icons.notifications_active_outlined,
                    onChanged: (o) => setState(() => _reminder = o),
                  ),
                  if (_reminder == _ReminderOption.custom) ...[
                    gap12,
                    TimeSelector(
                      label: 'Remind me at',
                      selected: _customReminder,
                      allowClear: false,
                      onChanged: (t) => setState(() => _customReminder = t),
                    ),
                  ],
                  gap24,
                  const FieldLabel('Estimated time'),
                  PillSelector<int?>(
                    options: const [null, 15, 30, 45, 60, 90, 120],
                    selected: _estimate,
                    labelOf: (m) => m == null ? 'None' : (m < 60 ? '${m}m' : '${m ~/ 60}h${m % 60 == 0 ? '' : ' ${m % 60}m'}'),
                    onChanged: (m) => setState(() => _estimate = m),
                  ),
                  gap24,
                  FieldLabel('Subtasks (${_subtasks.where((s) => s.isCompleted).length}/${_subtasks.length})'),
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                    child: Column(
                      children: [
                        for (var i = 0; i < _subtasks.length; i++)
                          Row(
                            children: [
                              Checkbox(
                                value: _subtasks[i].isCompleted,
                                onChanged: (v) => setState(() {
                                  _subtasks[i] = _subtasks[i].copyWith(isCompleted: v ?? false);
                                }),
                              ),
                              Expanded(
                                child: Text(
                                  _subtasks[i].title,
                                  style: context.textTheme.bodyMedium?.copyWith(
                                    decoration: _subtasks[i].isCompleted ? TextDecoration.lineThrough : null,
                                    color: _subtasks[i].isCompleted ? p.textTertiary : p.textPrimary,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove',
                                icon: Icon(Icons.close_rounded, size: 18, color: p.textTertiary),
                                onPressed: () => setState(() => _subtasks.removeAt(i)),
                              ),
                            ],
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _subtaskInput,
                                textCapitalization: TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  hintText: 'Add a subtask',
                                  prefixIcon: Icon(Icons.add_rounded, size: 20),
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                ),
                                onSubmitted: (_) => _addSubtask(),
                              ),
                            ),
                            TextButton(onPressed: _addSubtask, child: const Text('Add')),
                          ],
                        ),
                      ],
                    ),
                  ),
                  gap32,
                  PrimaryButton(
                    label: _isEditing ? 'Save changes' : 'Create task',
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
