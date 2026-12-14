import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/medicine.dart';
import 'medicine_providers.dart';

class MedicineScreen extends ConsumerWidget {
  const MedicineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doses = ref.watch(todayDosesProvider);
    final medicines = ref.watch(medicinesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medicine'),
        actions: [
          IconButton(
            tooltip: 'Add medicine',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push(Routes.medicineEditor),
          ),
          gap8,
        ],
      ),
      body: AsyncValueView<List<Medicine>>(
        value: medicines,
        data: (meds) {
          if (meds.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.medication_rounded,
              title: 'No medicines yet',
              message: 'Add medicines and supplements to get reminders and track every dose.',
              actionLabel: 'Add medicine',
              accent: AppColors.medicine,
              onAction: () => context.push(Routes.medicineEditor),
            );
          }
          final todays = doses.dataOrNull ?? const <MedicineDose>[];
          final taken = todays.where((d) => d.status == DoseStatus.taken).length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            children: [
              AppCard(
                child: Row(
                  children: [
                    ProgressRing(
                      progress: todays.isEmpty ? 0 : taken / todays.length,
                      color: AppColors.medicine,
                      size: 64,
                      strokeWidth: 7,
                      child: const Icon(Icons.medication_rounded, color: AppColors.medicine),
                    ),
                    gap16,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            todays.isEmpty ? 'No doses today' : '$taken of ${todays.length} doses taken',
                            style: context.textTheme.titleMedium,
                          ),
                          gap4,
                          Text(
                            _nextDoseLabel(todays),
                            style: context.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (todays.isNotEmpty) ...[
                gap8,
                const SectionHeader(title: "Today's schedule"),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Column(children: [for (final d in todays) _DoseRow(dose: d)]),
                ),
              ],
              gap8,
              const SectionHeader(title: 'Your medicines'),
              for (final m in meds)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    onTap: () => context.push(Routes.medicineEditorFor(id: m.id)),
                    child: Row(
                      children: [
                        IconBadge(icon: Icons.medication_liquid_rounded, color: Color(m.color)),
                        gap12,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                style: context.textTheme.titleSmall?.copyWith(
                                  color: m.isActive ? null : context.palette.textTertiary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  if (m.dosage.isNotEmpty) m.dosage,
                                  m.times.map(Fmt.minuteOfDay).join(', '),
                                  if (!m.isActive) 'Paused',
                                ].join(' · '),
                                style: context.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (m.stock != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: (m.isLowStock ? AppColors.warning : context.palette.surfaceAlt)
                                  .withValues(alpha: m.isLowStock ? 0.16 : 1),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              '${m.stock} left',
                              style: context.textTheme.labelMedium?.copyWith(
                                color: m.isLowStock ? AppColors.warning : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _nextDoseLabel(List<MedicineDose> doses) {
    for (final d in doses) {
      if (d.status == DoseStatus.pending) {
        return 'Next: ${d.medicine.name} at ${Fmt.time(d.scheduledAt)}';
      }
    }
    final missed = doses.where((d) => d.status == DoseStatus.missed).length;
    if (missed > 0) return '$missed missed — tap a dose to log it';
    return doses.isEmpty ? 'Enjoy your day' : 'All done for today';
  }
}

class _DoseRow extends ConsumerWidget {
  const _DoseRow({required this.dose});

  final MedicineDose dose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useCases = ref.read(medicineUseCasesProvider);
    final (color, label) = switch (dose.status) {
      DoseStatus.taken => (AppColors.success, 'Taken'),
      DoseStatus.skipped => (context.palette.textTertiary, 'Skipped'),
      DoseStatus.missed => (AppColors.error, 'Missed'),
      DoseStatus.pending => (AppColors.medicine, 'Due'),
    };
    final logged = dose.status == DoseStatus.taken || dose.status == DoseStatus.skipped;

    return NotificationTile(
      icon: switch (dose.status) {
        DoseStatus.taken => Icons.check_circle_rounded,
        DoseStatus.skipped => Icons.remove_circle_outline_rounded,
        DoseStatus.missed => Icons.error_outline_rounded,
        DoseStatus.pending => Icons.schedule_rounded,
      },
      accent: color,
      title: dose.medicine.name,
      subtitle: '${Fmt.time(dose.scheduledAt)}${dose.medicine.dosage.isEmpty ? '' : ' · ${dose.medicine.dosage}'} · $label',
      trailing: logged
          ? TextButton(onPressed: () => useCases.undo(dose), child: const Text('Undo'))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Skip',
                  icon: Icon(Icons.close_rounded, color: context.palette.textTertiary),
                  onPressed: () => useCases.skip(dose),
                ),
                IconButton.filled(
                  tooltip: 'Take',
                  style: IconButton.styleFrom(backgroundColor: AppColors.medicine),
                  icon: const Icon(Icons.check_rounded, color: Colors.white),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    useCases.take(dose);
                  },
                ),
              ],
            ),
    );
  }
}
