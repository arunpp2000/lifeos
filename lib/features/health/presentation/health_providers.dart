import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/states.dart';
import '../data/drift_health_repository.dart';
import '../domain/health.dart';

final healthRepositoryProvider = Provider<HealthRepository>(
  (ref) => DriftHealthRepository(ref.watch(databaseProvider)),
);

final waterInRangeProvider = StreamProvider.family<List<WaterLog>, DateRange>(
  (ref, r) => ref.watch(healthRepositoryProvider).watchWater(r.start, r.end),
);

final workoutsInRangeProvider = StreamProvider.family<List<Workout>, DateRange>(
  (ref, r) => ref.watch(healthRepositoryProvider).watchWorkouts(r.start, r.end),
);

final todayWaterProvider = Provider<AsyncValue<List<WaterLog>>>((ref) {
  return ref.watch(waterInRangeProvider(DateRange.day(ref.watch(currentDayProvider))));
});

final todayWorkoutsProvider = Provider<AsyncValue<List<Workout>>>((ref) {
  return ref.watch(workoutsInRangeProvider(DateRange.day(ref.watch(currentDayProvider))));
});

final todayWaterMlProvider = Provider<int>(
  (ref) => HealthStats.totalMl(ref.watch(todayWaterProvider).dataOrNull ?? const []),
);

final todayWorkoutMinutesProvider = Provider<int>(
  (ref) => HealthStats.totalMinutes(ref.watch(todayWorkoutsProvider).dataOrNull ?? const []),
);

extension WorkoutTypeUi on WorkoutType {
  IconData get icon => switch (this) {
        WorkoutType.run => Icons.directions_run_rounded,
        WorkoutType.walk => Icons.directions_walk_rounded,
        WorkoutType.cycle => Icons.directions_bike_rounded,
        WorkoutType.gym => Icons.fitness_center_rounded,
        WorkoutType.hiit => Icons.sports_gymnastics_rounded,
        WorkoutType.yoga => Icons.self_improvement_rounded,
        WorkoutType.swim => Icons.pool_rounded,
        WorkoutType.sports => Icons.sports_tennis_rounded,
        WorkoutType.other => Icons.bolt_rounded,
      };
}
