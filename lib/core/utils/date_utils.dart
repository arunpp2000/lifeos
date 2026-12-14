/// Calendar helpers. All functions operate in device local time.
abstract final class Dates {
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime today() => dateOnly(DateTime.now());

  /// Adds calendar days while preserving wall-clock time (DST safe).
  static DateTime addDays(DateTime d, int days) => DateTime(
        d.year,
        d.month,
        d.day + days,
        d.hour,
        d.minute,
        d.second,
      );

  static bool isSameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  /// Whole calendar days from [a] to [b] (b - a), ignoring time of day.
  static int daysBetween(DateTime a, DateTime b) {
    final da = DateTime.utc(a.year, a.month, a.day);
    final db = DateTime.utc(b.year, b.month, b.day);
    return db.difference(da).inDays;
  }

  /// Monday of the week containing [d].
  static DateTime startOfWeek(DateTime d) =>
      dateOnly(DateTime(d.year, d.month, d.day - (d.weekday - 1)));

  static DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month);

  static DateTime endOfMonthExclusive(DateTime d) => DateTime(d.year, d.month + 1);

  /// Compact sortable key, e.g. 20261214.
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  static DateTime atMinuteOfDay(DateTime day, int minuteOfDay) =>
      DateTime(day.year, day.month, day.day, minuteOfDay ~/ 60, minuteOfDay % 60);

  static int minuteOfDay(DateTime d) => d.hour * 60 + d.minute;
}

/// Half-open date range [start, end).
class DateRange {
  const DateRange(this.start, this.end);

  factory DateRange.day(DateTime day) {
    final s = Dates.dateOnly(day);
    return DateRange(s, Dates.addDays(s, 1));
  }

  /// The [count] days ending with (and including) [lastDay].
  factory DateRange.lastDays(int count, DateTime lastDay) {
    final end = Dates.addDays(Dates.dateOnly(lastDay), 1);
    return DateRange(Dates.addDays(end, -count), end);
  }

  factory DateRange.month(DateTime anyDay) =>
      DateRange(Dates.startOfMonth(anyDay), Dates.endOfMonthExclusive(anyDay));

  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  int get lengthInDays => Dates.daysBetween(start, end);

  List<DateTime> get days =>
      [for (var i = 0; i < lengthInDays; i++) Dates.addDays(start, i)];

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'DateRange($start → $end)';
}
