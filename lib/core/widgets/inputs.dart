import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../utils/date_utils.dart';
import '../utils/formatters.dart';

class CustomTextField extends StatelessWidget {
  const CustomTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.maxLines = 1,
    this.minLines,
    this.keyboardType,
    this.validator,
    this.prefixIcon,
    this.suffix,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.obscureText = false,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.sentences,
    this.initialValue,
    this.enabled = true,
    this.autofillHints,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final int maxLines;
  final int? minLines;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final IconData? prefixIcon;
  final Widget? suffix;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool obscureText;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final String? initialValue;
  final bool enabled;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    final field = TextFormField(
      controller: controller,
      initialValue: initialValue,
      maxLines: obscureText ? 1 : maxLines,
      minLines: minLines,
      keyboardType: keyboardType,
      validator: validator,
      autofocus: autofocus,
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      onChanged: onChanged,
      obscureText: obscureText,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      enabled: enabled,
      autofillHints: autofillHints,
      style: context.textTheme.bodyLarge,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
        suffixIcon: suffix,
      ),
    );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label!),
        field,
      ],
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text.toUpperCase(), style: context.textTheme.labelSmall),
    );
  }
}

/// Tappable field that shows a date and opens the platform date picker.
class DateSelector extends StatelessWidget {
  const DateSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.label = 'Date',
    this.placeholder = 'No date',
    this.firstDate,
    this.lastDate,
    this.allowClear = true,
    this.icon = Icons.calendar_today_rounded,
  });

  final DateTime? selected;
  final ValueChanged<DateTime?> onChanged;
  final String label;
  final String placeholder;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool allowClear;
  final IconData icon;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final first = firstDate ?? DateTime(now.year - 5);
    final last = lastDate ?? DateTime(now.year + 10);
    var initial = selected ?? now;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) onChanged(Dates.dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    return _PickerTile(
      label: label,
      value: selected == null ? null : Fmt.relativeDay(selected!),
      placeholder: placeholder,
      icon: icon,
      onTap: () => _pick(context),
      onClear: allowClear && selected != null ? () => onChanged(null) : null,
    );
  }
}

/// Tappable field that shows a time and opens the platform time picker.
class TimeSelector extends StatelessWidget {
  const TimeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.label = 'Time',
    this.placeholder = 'No time',
    this.allowClear = true,
    this.icon = Icons.schedule_rounded,
  });

  final TimeOfDay? selected;
  final ValueChanged<TimeOfDay?> onChanged;
  final String label;
  final String placeholder;
  final bool allowClear;
  final IconData icon;

  Future<void> _pick(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: selected ?? TimeOfDay.now(),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return _PickerTile(
      label: label,
      value: selected?.format(context),
      placeholder: placeholder,
      icon: icon,
      onTap: () => _pick(context),
      onClear: allowClear && selected != null ? () => onChanged(null) : null,
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.icon,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String? value;
  final String placeholder;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: value == null ? p.textTertiary : AppColors.primary),
              gap12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: context.textTheme.labelSmall),
                    const SizedBox(height: 2),
                    Text(
                      value ?? placeholder,
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: value == null ? p.textTertiary : p.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (onClear != null)
                IconButton(
                  onPressed: onClear,
                  icon: Icon(Icons.close_rounded, size: 18, color: p.textTertiary),
                  visualDensity: VisualDensity.compact,
                )
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal week strip for choosing a day.
class DateStrip extends StatelessWidget {
  const DateStrip({
    super.key,
    required this.selected,
    required this.onChanged,
    this.markers = const {},
  });

  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  /// Day keys (see [Dates.dayKey]) that should show a dot.
  final Set<String> markers;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final weekStart = Dates.startOfWeek(selected);
    final today = Dates.today();
    return Row(
      children: [
        _arrow(context, Icons.chevron_left_rounded, () => onChanged(Dates.addDays(selected, -7))),
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Builder(builder: (context) {
              final day = Dates.addDays(weekStart, i);
              final isSelected = Dates.isSameDay(day, selected);
              final isToday = Dates.isSameDay(day, today);
              return GestureDetector(
                onTap: () => onChanged(day),
                child: AnimatedContainer(
                  duration: Motion.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(Radii.md),
                  ),
                  child: Column(
                    children: [
                      Text(
                        Fmt.weekdayLetter(day),
                        style: context.textTheme.labelSmall?.copyWith(
                          color: isSelected ? Colors.white70 : p.textTertiary,
                        ),
                      ),
                      gap6,
                      Text(
                        '${day.day}',
                        style: context.textTheme.titleSmall?.copyWith(
                          color: isSelected
                              ? Colors.white
                              : isToday
                                  ? AppColors.primary
                                  : p.textPrimary,
                        ),
                      ),
                      gap4,
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: markers.contains(Dates.dayKey(day))
                              ? (isSelected ? Colors.white : AppColors.primary)
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        _arrow(context, Icons.chevron_right_rounded, () => onChanged(Dates.addDays(selected, 7))),
      ],
    );
  }

  Widget _arrow(BuildContext context, IconData icon, VoidCallback onTap) => InkResponse(
        onTap: onTap,
        radius: 20,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(icon, color: context.palette.textTertiary),
        ),
      );
}

/// Single-select pill group.
class PillSelector<T> extends StatelessWidget {
  const PillSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
    this.colorOf,
    this.iconOf,
    this.scrollable = false,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  final Color Function(T)? colorOf;
  final IconData Function(T)? iconOf;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final pills = [
      for (final o in options)
        Pill(
          label: labelOf(o),
          selected: o == selected,
          color: colorOf?.call(o) ?? AppColors.primary,
          icon: iconOf?.call(o),
          onTap: () => onChanged(o),
        ),
    ];
    if (scrollable) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final p in pills) Padding(padding: const EdgeInsets.only(right: 8), child: p),
          ],
        ),
      );
    }
    return Wrap(spacing: 8, runSpacing: 8, children: pills);
  }
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = AppColors.primary,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.16) : p.surfaceAlt,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: selected ? color.withValues(alpha: 0.6) : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: selected ? color : p.textSecondary),
              gap6,
            ],
            Text(
              label,
              style: context.textTheme.labelLarge?.copyWith(
                fontSize: 13,
                color: selected ? color : p.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Row of color swatches.
class ColorPickerRow extends StatelessWidget {
  const ColorPickerRow({
    super.key,
    required this.colors,
    required this.selected,
    required this.onChanged,
  });

  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final c in colors)
          GestureDetector(
            onTap: () => onChanged(c),
            child: AnimatedContainer(
              duration: Motion.fast,
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  color: c.toARGB32() == selected.toARGB32()
                      ? context.palette.textPrimary
                      : Colors.transparent,
                  width: 2.5,
                ),
              ),
              child: c.toARGB32() == selected.toARGB32()
                  ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                  : null,
            ),
          ),
      ],
    );
  }
}
