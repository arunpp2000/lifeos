import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/task.dart';
import '../task_providers.dart';

class TaskTile extends ConsumerWidget {
  const TaskTile({super.key, required this.task, this.showDate = false, this.compact = false});

  final Task task;
  final bool showDate;
  final bool compact;

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final next = await ref.read(taskUseCasesProvider).toggleComplete(task);
    if (next != null && next.dueDate != null && context.mounted) {
      showAppSnack(context, 'Repeats ${Fmt.relativeDay(next.dueDate!).toLowerCase()}');
    }
  }

  Future<bool> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Delete task?',
      message: '"${task.title}" will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return false;
    final useCases = ref.read(taskUseCasesProvider);
    await useCases.delete(task);
    if (context.mounted) {
      showAppSnack(context, 'Task deleted', actionLabel: 'Undo', onAction: () => useCases.restore(task));
    }
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final category = ref.watch(categoryMapProvider)[task.categoryId];
    final priorityColor = AppColors.priority[task.priority.index];
    final today = Dates.today();
    final overdue = task.isOverdueOn(today);

    final meta = <Widget>[
      if (task.startTime != null)
        _Meta(
          icon: Icons.schedule_rounded,
          label: task.endTime == null
              ? Fmt.time(task.startTime!)
              : '${Fmt.time(task.startTime!)} – ${Fmt.time(task.endTime!)}',
        ),
      if (overdue)
        _Meta(
          icon: Icons.warning_amber_rounded,
          label: 'Overdue · ${Fmt.relativeDay(task.plannedDay!)}',
          color: AppColors.error,
        )
      else if (showDate && task.plannedDay != null)
        _Meta(icon: Icons.event_rounded, label: Fmt.relativeDay(task.plannedDay!)),
      if (category != null)
        _Meta(dotColor: Color(category.color), label: category.name),
      if (task.hasSubtasks)
        _Meta(
          icon: Icons.checklist_rounded,
          label: '${task.completedSubtaskCount}/${task.subtasks.length}',
        ),
      if (task.isRecurring) const _Meta(icon: Icons.repeat_rounded),
      if (task.reminderAt != null && !task.isCompleted)
        const _Meta(icon: Icons.notifications_none_rounded),
    ];

    return Dismissible(
      key: ValueKey('task-${task.id}'),
      background: _SwipeBackground(
        alignment: Alignment.centerLeft,
        color: AppColors.success,
        icon: task.isCompleted ? Icons.undo_rounded : Icons.check_rounded,
      ),
      secondaryBackground: const _SwipeBackground(
        alignment: Alignment.centerRight,
        color: AppColors.error,
        icon: Icons.delete_outline_rounded,
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await _toggle(context, ref);
        } else {
          await _delete(context, ref);
        }
        // The list updates from the database stream; never let Dismissible
        // remove the widget itself.
        return false;
      },
      child: AppCard(
        padding: EdgeInsets.fromLTRB(12, compact ? 10 : 12, 14, compact ? 10 : 12),
        onTap: () => context.push(Routes.taskEditorFor(id: task.id)),
        child: Row(
          children: [
            _CheckCircle(
              checked: task.isCompleted,
              color: priorityColor,
              onTap: () => _toggle(context, ref),
            ),
            gap12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: Motion.fast,
                    style: context.textTheme.titleSmall!.copyWith(
                      color: task.isCompleted ? p.textTertiary : p.textPrimary,
                      decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                      decorationColor: p.textTertiary,
                    ),
                    child: Text(task.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                  if (meta.isNotEmpty && !compact) ...[
                    gap6,
                    Wrap(spacing: 12, runSpacing: 4, children: meta),
                  ],
                ],
              ),
            ),
            if (task.priority.index >= TaskPriority.high.index && !task.isCompleted) ...[
              gap8,
              Icon(Icons.flag_rounded, size: 18, color: priorityColor),
            ],
          ],
        ),
      ),
    );
  }
}

class _CheckCircle extends StatelessWidget {
  const _CheckCircle({required this.checked, required this.color, required this.onTap});

  final bool checked;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: checked,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: AnimatedContainer(
            duration: Motion.fast,
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: checked ? AppColors.success : Colors.transparent,
              border: Border.all(color: checked ? AppColors.success : color, width: 2),
            ),
            child: AnimatedSwitcher(
              duration: Motion.fast,
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: checked
                  ? const Icon(Icons.check_rounded, key: ValueKey(true), size: 16, color: Colors.white)
                  : const SizedBox(key: ValueKey(false)),
            ),
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({this.icon, this.label, this.color, this.dotColor});

  final IconData? icon;
  final String? label;
  final Color? color;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.palette.textTertiary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dotColor != null)
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
        if (icon != null) Icon(icon, size: 14, color: c),
        if (label != null) ...[
          const SizedBox(width: 4),
          Text(label!, style: context.textTheme.labelMedium?.copyWith(color: c, fontWeight: FontWeight.w500)),
        ],
      ],
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({required this.alignment, required this.color, required this.icon});

  final Alignment alignment;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Icon(icon, color: color),
    );
  }
}
