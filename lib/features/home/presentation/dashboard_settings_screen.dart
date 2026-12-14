import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/dashboard_section.dart';
import 'dashboard_sections.dart';

class DashboardSettingsScreen extends ConsumerWidget {
  const DashboardSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final order = settings.dashboardOrder;
    final hidden = settings.hiddenSections;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customize dashboard'),
        actions: [
          TextButton(
            onPressed: () => controller.save(
              (s) => s.copyWith(dashboardOrder: DashboardSection.defaultOrder, hiddenSections: const {}),
            ),
            child: const Text('Reset'),
          ),
          gap8,
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              'Drag to reorder. Switch off what you don’t need.',
              style: context.textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              itemCount: order.length,
              buildDefaultDragHandles: false,
              proxyDecorator: (child, _, __) => Material(color: Colors.transparent, child: child),
              onReorder: (oldIndex, newIndex) {
                final list = [...order];
                if (newIndex > oldIndex) newIndex -= 1;
                final item = list.removeAt(oldIndex);
                list.insert(newIndex, item);
                controller.save((s) => s.copyWith(dashboardOrder: list));
              },
              itemBuilder: (context, i) {
                final section = order[i];
                final visible = !hidden.contains(section);
                return Padding(
                  key: ValueKey(section),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    child: Row(
                      children: [
                        ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(Icons.drag_indicator_rounded, color: context.palette.textTertiary),
                          ),
                        ),
                        IconBadge(
                          icon: section.icon,
                          color: visible ? AppColors.primary : context.palette.textTertiary,
                          size: 34,
                        ),
                        gap12,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(section.label, style: context.textTheme.titleSmall),
                              Text(section.description, style: context.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Switch(
                          value: visible,
                          onChanged: (v) {
                            final next = {...hidden};
                            v ? next.remove(section) : next.add(section);
                            controller.save((s) => s.copyWith(hiddenSections: next));
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
