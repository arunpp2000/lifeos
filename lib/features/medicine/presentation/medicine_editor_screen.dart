import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/widgets.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/medicine.dart';
import 'medicine_providers.dart';

class MedicineEditorScreen extends ConsumerStatefulWidget {
  const MedicineEditorScreen({super.key, this.medicineId});

  final String? medicineId;

  @override
  ConsumerState<MedicineEditorScreen> createState() => _MedicineEditorScreenState();
}

class _MedicineEditorScreenState extends ConsumerState<MedicineEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _dosage = TextEditingController();
  final _instructions = TextEditingController();
  final _stock = TextEditingController();

  Medicine? _original;
  bool _loading = true;
  bool _saving = false;
  List<int> _times = [8 * 60];
  DateTime _start = Dates.today();
  DateTime? _end;
  bool _active = true;
  Color _color = AppColors.picker[7];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.medicineId;
    if (id != null) {
      final m = await ref.read(medicineRepositoryProvider).getMedicine(id);
      if (m != null) {
        _original = m;
        _name.text = m.name;
        _dosage.text = m.dosage;
        _instructions.text = m.instructions ?? '';
        _stock.text = m.stock?.toString() ?? '';
        _times = [...m.times];
        _start = m.startDate;
        _end = m.endDate;
        _active = m.isActive;
        _color = Color(m.color);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _instructions.dispose();
    _stock.dispose();
    super.dispose();
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 20, minute: 0));
    if (picked == null) return;
    final minute = picked.hour * 60 + picked.minute;
    if (_times.contains(minute)) return;
    setState(() => _times = [..._times, minute]..sort());
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_times.isEmpty) {
      showAppSnack(context, 'Add at least one reminder time');
      return;
    }
    if (_end != null && _end!.isBefore(_start)) {
      showAppSnack(context, 'End date must be after the start date');
      return;
    }
    setState(() => _saving = true);
    final instructions = _instructions.text.trim();
    final medicine = Medicine(
      id: _original?.id ?? Ids.newId(),
      name: _name.text.trim(),
      dosage: _dosage.text.trim(),
      instructions: instructions.isEmpty ? null : instructions,
      times: _times,
      startDate: _start,
      endDate: _end,
      isActive: _active,
      stock: int.tryParse(_stock.text.trim()),
      color: _color.toARGB32(),
    );
    if (ref.read(settingsProvider).notificationsEnabled) {
      await ref.read(notificationServiceProvider).requestPermission();
    }
    await ref.read(medicineUseCasesProvider).save(medicine);
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final m = _original;
    if (m == null) return;
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Delete ${m.name}?',
      message: 'Reminders will stop. Your dose history is kept.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(medicineUseCasesProvider).delete(m);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_original == null ? 'Add medicine' : 'Edit medicine'),
        actions: [
          if (_original != null)
            IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded), onPressed: _delete),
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
                    controller: _name,
                    label: 'Name',
                    hint: 'e.g. Vitamin D',
                    autofocus: _original == null,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
                  ),
                  gap16,
                  Row(
                    children: [
                      Expanded(child: CustomTextField(controller: _dosage, label: 'Dosage', hint: '1 tablet, 5 ml')),
                      gap12,
                      Expanded(
                        child: CustomTextField(
                          controller: _stock,
                          label: 'Stock (optional)',
                          hint: 'Doses left',
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        ),
                      ),
                    ],
                  ),
                  gap16,
                  CustomTextField(
                    controller: _instructions,
                    label: 'Instructions (optional)',
                    hint: 'e.g. After breakfast',
                  ),
                  gap24,
                  const FieldLabel('Reminder times'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _times)
                        InputChip(
                          label: Text(Fmt.minuteOfDay(t)),
                          avatar: const Icon(Icons.alarm_rounded, size: 18),
                          onDeleted: () => setState(() => _times = _times.where((x) => x != t).toList()),
                          backgroundColor: context.palette.surfaceAlt,
                          side: BorderSide(color: context.palette.border),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                        ),
                      ActionChip(
                        label: const Text('Add time'),
                        avatar: const Icon(Icons.add_rounded, size: 18),
                        onPressed: _addTime,
                        backgroundColor: AppColors.medicine.withValues(alpha: 0.12),
                        side: BorderSide(color: AppColors.medicine.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                      ),
                    ],
                  ),
                  gap24,
                  const FieldLabel('Course'),
                  Row(
                    children: [
                      Expanded(
                        child: DateSelector(
                          label: 'Start',
                          selected: _start,
                          allowClear: false,
                          onChanged: (d) => setState(() => _start = d ?? Dates.today()),
                        ),
                      ),
                      gap12,
                      Expanded(
                        child: DateSelector(
                          label: 'End',
                          placeholder: 'Ongoing',
                          selected: _end,
                          onChanged: (d) => setState(() => _end = d),
                        ),
                      ),
                    ],
                  ),
                  gap24,
                  const FieldLabel('Color'),
                  ColorPickerRow(colors: AppColors.picker, selected: _color, onChanged: (c) => setState(() => _color = c)),
                  gap16,
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    subtitle: const Text('Pause to stop reminders without deleting'),
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                  ),
                  gap24,
                  PrimaryButton(
                    label: _original == null ? 'Add medicine' : 'Save changes',
                    icon: Icons.check_rounded,
                    color: AppColors.medicine,
                    isLoading: _saving,
                    onPressed: _save,
                  ),
                  gap12,
                  Text(
                    'LifeOS reminders are not a substitute for medical advice. '
                    'Follow your doctor’s and pharmacist’s instructions.',
                    style: context.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
    );
  }
}
