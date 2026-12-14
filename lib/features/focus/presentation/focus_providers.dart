import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/services/native_bridge.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/states.dart';
import '../data/drift_focus_repository.dart';
import '../domain/focus_session.dart';

final focusRepositoryProvider = Provider<FocusRepository>(
  (ref) => DriftFocusRepository(ref.watch(databaseProvider)),
);

final focusSessionsInRangeProvider =
    StreamProvider.family<List<FocusSession>, DateRange>((ref, range) {
  return ref.watch(focusRepositoryProvider).watchBetween(range.start, range.end);
});

final todayFocusSessionsProvider = Provider<AsyncValue<List<FocusSession>>>((ref) {
  final today = ref.watch(currentDayProvider);
  return ref.watch(focusSessionsInRangeProvider(DateRange.day(today)));
});

final todayFocusMinutesProvider = Provider<int>((ref) {
  final sessions = ref.watch(todayFocusSessionsProvider).dataOrNull ?? const <FocusSession>[];
  return FocusStats.totalMinutes(sessions);
});

final screenTimeProvider = FutureProvider.autoDispose<ScreenTimeReport>((ref) {
  return ref.watch(nativeBridgeProvider).todayScreenTime();
});
