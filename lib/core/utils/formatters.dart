import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'date_utils.dart';

abstract final class Fmt {
  static final _dayHeader = DateFormat('EEEE, d MMMM');
  static final _shortDate = DateFormat('d MMM');
  static final _shortDateYear = DateFormat('d MMM yyyy');
  static final _time = DateFormat('h:mm a');
  static final _weekdayShort = DateFormat('E');
  static final _monthYear = DateFormat('MMMM yyyy');

  static String dayHeader(DateTime d) => _dayHeader.format(d);
  static String time(DateTime d) => _time.format(d);
  static String weekdayShort(DateTime d) => _weekdayShort.format(d);
  static String weekdayLetter(DateTime d) => _weekdayShort.format(d).substring(0, 1);
  static String monthYear(DateTime d) => _monthYear.format(d);

  static String shortDate(DateTime d) =>
      d.year == DateTime.now().year ? _shortDate.format(d) : _shortDateYear.format(d);

  /// "Today", "Tomorrow", "Yesterday", weekday name within a week, or a date.
  static String relativeDay(DateTime d) {
    final diff = Dates.daysBetween(Dates.today(), d);
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    if (diff > 1 && diff < 7) return DateFormat('EEEE').format(d);
    return shortDate(d);
  }

  static String minuteOfDay(int minutes) =>
      time(Dates.atMinuteOfDay(DateTime.now(), minutes));

  /// 95 -> "1h 35m", 40 -> "40m".
  static String minutes(int totalMinutes) {
    if (totalMinutes < 60) return '${totalMinutes}m';
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  /// mm:ss or h:mm:ss for timers.
  static String clock(Duration d) {
    final neg = d.isNegative;
    final abs = d.abs();
    final h = abs.inHours;
    final m = abs.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = abs.inSeconds.remainder(60).toString().padLeft(2, '0');
    final body = h > 0 ? '$h:$m:$s' : '$m:$s';
    return neg ? '-$body' : body;
  }

  static String ml(int ml) => ml >= 1000 ? '${(ml / 1000).toStringAsFixed(ml % 1000 == 0 ? 0 : 1)} L' : '$ml ml';

  static String percent(double ratio) => '${(ratio * 100).round()}%';

  static String greeting([DateTime? at]) {
    final h = (at ?? DateTime.now()).hour;
    if (h < 5) return 'Good night';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    if (h < 21) return 'Good evening';
    return 'Good night';
  }

  static String timeOfDay(BuildContext context, TimeOfDay t) => t.format(context);
}

/// Formats money stored as integer minor units (e.g. paise / cents).
class MoneyFormatter {
  MoneyFormatter(this.currencyCode)
      : _format = NumberFormat.simpleCurrency(name: currencyCode),
        _compact = NumberFormat.compactSimpleCurrency(name: currencyCode);

  final String currencyCode;
  final NumberFormat _format;
  final NumberFormat _compact;

  String get symbol => _format.currencySymbol;

  String format(int minor) => _format.format(minor / 100);

  String compact(int minor) =>
      minor.abs() >= 1000000 ? _compact.format(minor / 100) : format(minor);

  /// Parses user input like "1,250.50" into minor units. Returns null if invalid.
  static int? parseToMinor(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^0-9.]'), '');
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    if (value == null || value < 0) return null;
    return (value * 100).round();
  }

  static String defaultCurrencyForLocale(String localeName) {
    try {
      return NumberFormat.simpleCurrency(locale: localeName).currencyName ?? 'USD';
    } catch (_) {
      return 'USD';
    }
  }
}
