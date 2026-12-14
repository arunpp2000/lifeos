import '../../../core/utils/date_utils.dart';

enum FocusMode {
  pomodoro('Pomodoro'),
  deepWork('Deep work'),
  custom('Custom');

  const FocusMode(this.label);
  final String label;

  static FocusMode parse(String? raw) =>
      values.firstWhere((m) => m.name == raw, orElse: () => FocusMode.pomodoro);
}

class FocusSession {
  const FocusSession({
    required this.id,
    this.taskId,
    required this.label,
    required this.mode,
    required this.plannedMinutes,
    required this.actualSeconds,
    required this.startedAt,
    this.endedAt,
    this.completed = false,
    this.interruptions = 0,
  });

  final String id;
  final String? taskId;
  final String label;
  final FocusMode mode;
  final int plannedMinutes;
  final int actualSeconds;
  final DateTime startedAt;
  final DateTime? endedAt;
  final bool completed;
  final int interruptions;

  int get minutes => (actualSeconds / 60).round();
}

abstract interface class FocusRepository {
  Stream<List<FocusSession>> watchBetween(DateTime start, DateTime end);

  Future<List<FocusSession>> getBetween(DateTime start, DateTime end);

  Future<void> save(FocusSession session);

  Future<void> delete(String id);
}

abstract final class FocusStats {
  static int totalMinutes(Iterable<FocusSession> sessions) =>
      (sessions.fold<int>(0, (sum, s) => sum + s.actualSeconds) / 60).round();

  static Map<String, int> minutesByDay(Iterable<FocusSession> sessions) {
    final seconds = <String, int>{};
    for (final s in sessions) {
      final k = Dates.dayKey(s.startedAt);
      seconds[k] = (seconds[k] ?? 0) + s.actualSeconds;
    }
    return seconds.map((k, v) => MapEntry(k, (v / 60).round()));
  }
}
