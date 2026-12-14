import '../../../core/utils/date_utils.dart';

class WaterLog {
  const WaterLog({required this.id, required this.amountMl, required this.loggedAt});

  final String id;
  final int amountMl;
  final DateTime loggedAt;
}

enum WorkoutType {
  run('Run'),
  walk('Walk'),
  cycle('Cycle'),
  gym('Strength'),
  hiit('HIIT'),
  yoga('Yoga'),
  swim('Swim'),
  sports('Sports'),
  other('Other');

  const WorkoutType(this.label);
  final String label;

  static WorkoutType parse(String? raw) =>
      values.firstWhere((t) => t.name == raw, orElse: () => WorkoutType.other);
}

class Workout {
  const Workout({
    required this.id,
    required this.type,
    required this.durationMinutes,
    this.calories,
    this.notes,
    required this.performedAt,
  });

  final String id;
  final WorkoutType type;
  final int durationMinutes;
  final int? calories;
  final String? notes;
  final DateTime performedAt;
}

abstract interface class HealthRepository {
  Stream<List<WaterLog>> watchWater(DateTime start, DateTime end);

  Stream<List<Workout>> watchWorkouts(DateTime start, DateTime end);

  Future<void> addWater(int amountMl, {DateTime? at});

  Future<void> deleteWater(String id);

  Future<void> saveWorkout(Workout workout);

  Future<void> deleteWorkout(String id);
}

abstract final class HealthStats {
  static int totalMl(Iterable<WaterLog> logs) => logs.fold(0, (s, l) => s + l.amountMl);

  static int totalMinutes(Iterable<Workout> w) => w.fold(0, (s, x) => s + x.durationMinutes);

  static Map<String, int> waterByDay(Iterable<WaterLog> logs) {
    final m = <String, int>{};
    for (final l in logs) {
      final k = Dates.dayKey(l.loggedAt);
      m[k] = (m[k] ?? 0) + l.amountMl;
    }
    return m;
  }

  static Map<String, int> workoutMinutesByDay(Iterable<Workout> workouts) {
    final m = <String, int>{};
    for (final w in workouts) {
      final k = Dates.dayKey(w.performedAt);
      m[k] = (m[k] ?? 0) + w.durationMinutes;
    }
    return m;
  }
}
