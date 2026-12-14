import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/task.dart';
import '../domain/task_logic.dart';
import 'task_providers.dart';
import 'widgets/task_tile.dart';

enum _TaskView {
  day('Day', Icons.today_rounded),
  upcoming('Upcoming', Icons.date_range_rounded),
  inbox('Someday', Icons.inbox_rounded),
  completed('Done', Icons.task_alt_rounded);

  const _TaskView(this.label, this.icon);
  final String label;
  final IconData icon;
}

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  _TaskView _view = _TaskView.day;
  DateTime _selectedDay = Dates.today();
  String? _categoryId;
  bool _searching = false;
  bool _showCompleted = true;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _query = '';
        _searchController.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(tasksProvider);
    final today = ref.watch(currentDayProvider);
    final categories = ref.watch(taskCategoriesProvider).dataOrNull ?? const <TaskCategory>[];

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search tasks',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text('Tasks'),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
            onPressed: _toggleSearch,
          ),
          gap8,
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'tasks-fab',
        tooltip: 'New task',
        onPressed: () => context.push(
          Routes.taskEditorFor(date: _view == _TaskView.day ? _selectedDay : null),
        ),
        child: const Icon(Icons.add_rounded),
      ),
      body: AsyncValueView<List<Task>>(
        value: tasksAsync,
        data: (all) {
          final filtered = _categoryId == null
              ? all
              : all.where((t) => t.categoryId == _categoryId).toList();
          if (_query.trim().isNotEmpty) {
            return _SearchResults(tasks: TaskQueries.search(filtered, _query));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
            children: [
              PillSelector<_TaskView>(
                options: _TaskView.values,
                selected: _view,
                labelOf: (v) => v.label,
                iconOf: (v) => v.icon,
                onChanged: (v) => setState(() => _view = v),
                scrollable: true,
              ),
              gap16,
              if (categories.isNotEmpty) ...[
                _CategoryFilter(
                  categories: categories,
                  selected: _categoryId,
                  onChanged: (id) => setState(() => _categoryId = id),
                ),
                gap16,
              ],
              ...switch (_view) {
                _TaskView.day => _buildDay(context, filtered, today),
                _TaskView.upcoming => _buildUpcoming(context, filtered, today),
                _TaskView.inbox => _buildInbox(context, filtered),
                _TaskView.completed => _buildCompleted(context, filtered),
              },
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildDay(BuildContext context, List<Task> tasks, DateTime today) {
    final isToday = Dates.isSameDay(_selectedDay, today);
    final markers = {
      for (final t in tasks)
        if (!t.isCompleted && t.plannedDay != null) Dates.dayKey(t.plannedDay!),
    };
    final overdue = isToday ? TaskQueries.overdue(tasks, today) : const <Task>[];
    final dayTasks = TaskQueries.sorted(tasks.where((t) => t.isRelevantOn(_selectedDay)));
    final open = dayTasks.where((t) => !t.isCompleted).toList();
    final scheduled = open.where((t) => t.startTime != null).toList();
    final anytime = open.where((t) => t.startTime == null).toList();
    final done = dayTasks.where((t) => t.isCompleted).toList();
    final total = dayTasks.length;

    return [
      DateStrip(
        selected: _selectedDay,
        markers: markers,
        onChanged: (d) => setState(() => _selectedDay = d),
      ),
      gap16,
      AppCard(
        child: Row(
          children: [
            ProgressRing(
              progress: total == 0 ? 0 : done.length / total,
              color: AppColors.tasks,
              size: 52,
              strokeWidth: 6,
              child: Text(
                total == 0 ? '–' : '${(done.length / total * 100).round()}%',
                style: context.textTheme.labelMedium?.copyWith(color: context.palette.textPrimary),
              ),
            ),
            gap16,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(Fmt.relativeDay(_selectedDay), style: context.textTheme.titleMedium),
                  gap4,
                  Text(
                    total == 0
                        ? 'Nothing planned yet'
                        : '${done.length} of $total done${overdue.isNotEmpty ? ' · ${overdue.length} overdue' : ''}',
                    style: context.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (!isToday)
              TextButton(
                onPressed: () => setState(() => _selectedDay = today),
                child: const Text('Today'),
              ),
          ],
        ),
      ),
      gap16,
      if (total == 0 && overdue.isEmpty)
        EmptyStateWidget(
          icon: Icons.wb_sunny_outlined,
          title: 'A clear day',
          message: 'Plan something meaningful for ${Fmt.relativeDay(_selectedDay).toLowerCase()}.',
          actionLabel: 'Add task',
          onAction: () => context.push(Routes.taskEditorFor(date: _selectedDay)),
          compact: true,
        ),
      if (overdue.isNotEmpty) ..._section('Overdue', overdue, showDate: true),
      if (scheduled.isNotEmpty) ..._section('Scheduled', scheduled),
      if (anytime.isNotEmpty) ..._section(scheduled.isEmpty ? 'To do' : 'Anytime', anytime),
      if (done.isNotEmpty) ...[
        SectionHeader(
          title: 'Completed (${done.length})',
          actionLabel: _showCompleted ? 'Hide' : 'Show',
          onAction: () => setState(() => _showCompleted = !_showCompleted),
        ),
        if (_showCompleted) ..._tiles(done),
      ],
    ];
  }

  List<Widget> _buildUpcoming(BuildContext context, List<Task> tasks, DateTime today) {
    final upcoming = TaskQueries.upcoming(tasks, today, days: 30);
    if (upcoming.isEmpty) {
      return [
        EmptyStateWidget(
          icon: Icons.event_available_rounded,
          title: 'Nothing coming up',
          message: 'Tasks scheduled for the next 30 days will appear here.',
          actionLabel: 'Plan a task',
          onAction: () => context.push(Routes.taskEditorFor(date: Dates.addDays(today, 1))),
        ),
      ];
    }
    final widgets = <Widget>[];
    DateTime? current;
    for (final t in upcoming) {
      final day = t.plannedDay!;
      if (!Dates.isSameDay(current, day)) {
        current = day;
        widgets.add(SectionHeader(title: '${Fmt.relativeDay(day)} · ${Fmt.shortDate(day)}'));
      }
      widgets.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: TaskTile(task: t)));
    }
    return widgets;
  }

  List<Widget> _buildInbox(BuildContext context, List<Task> tasks) {
    final inbox = TaskQueries.inbox(tasks);
    if (inbox.isEmpty) {
      return [
        EmptyStateWidget(
          icon: Icons.inbox_rounded,
          title: 'Someday list is empty',
          message: 'Tasks without a date land here. Capture ideas before they slip away.',
          actionLabel: 'Capture a task',
          onAction: () => context.push(Routes.taskEditor),
        ),
      ];
    }
    return _tiles(inbox);
  }

  List<Widget> _buildCompleted(BuildContext context, List<Task> tasks) {
    final done = TaskQueries.completed(tasks);
    if (done.isEmpty) {
      return [
        const EmptyStateWidget(
          icon: Icons.task_alt_rounded,
          title: 'No completed tasks yet',
          message: 'Finished tasks are kept here as a record of your progress.',
          accent: AppColors.success,
        ),
      ];
    }
    final widgets = <Widget>[];
    DateTime? current;
    for (final t in done.take(200)) {
      final day = Dates.dateOnly(t.completedAt ?? t.updatedAt);
      if (!Dates.isSameDay(current, day)) {
        current = day;
        widgets.add(SectionHeader(title: Fmt.relativeDay(day)));
      }
      widgets.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: TaskTile(task: t, compact: true)));
    }
    return widgets;
  }

  List<Widget> _section(String title, List<Task> tasks, {bool showDate = false}) => [
        SectionHeader(title: title),
        ..._tiles(tasks, showDate: showDate),
        gap8,
      ];

  List<Widget> _tiles(List<Task> tasks, {bool showDate = false}) => [
        for (final t in tasks)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TaskTile(task: t, showDate: showDate),
          ),
      ];
}

class _CategoryFilter extends StatelessWidget {
  const _CategoryFilter({required this.categories, required this.selected, required this.onChanged});

  final List<TaskCategory> categories;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Pill(label: 'All', selected: selected == null, onTap: () => onChanged(null)),
          for (final c in categories)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Pill(
                label: c.name,
                selected: selected == c.id,
                color: Color(c.color),
                onTap: () => onChanged(selected == c.id ? null : c.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({required this.tasks});

  final List<Task> tasks;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.search_off_rounded,
        title: 'No matches',
        message: 'Try a different word, or search in notes and subtasks.',
      );
    }
    final sorted = TaskQueries.sorted(tasks);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      itemCount: sorted.length,
      separatorBuilder: (_, __) => gap8,
      itemBuilder: (_, i) => TaskTile(task: sorted[i], showDate: true),
    );
  }
}
