import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/states.dart';
import '../data/drift_medicine_repository.dart';
import '../domain/medicine.dart';

final medicineRepositoryProvider = Provider<MedicineRepository>(
  (ref) => DriftMedicineRepository(ref.watch(databaseProvider)),
);

final medicineUseCasesProvider = Provider<MedicineUseCases>(
  (ref) => MedicineUseCases(ref.watch(medicineRepositoryProvider), ref.watch(reminderSchedulerProvider)),
);

final medicinesProvider = StreamProvider<List<Medicine>>(
  (ref) => ref.watch(medicineRepositoryProvider).watchMedicines(),
);

final medicineLogsInRangeProvider = StreamProvider.family<List<MedicineLog>, DateRange>(
  (ref, r) => ref.watch(medicineRepositoryProvider).watchLogs(r.start, r.end),
);

/// Ticks every minute so dose states (pending → missed) stay current.
final minuteClockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});

final todayDosesProvider = Provider<AsyncValue<List<MedicineDose>>>((ref) {
  final today = ref.watch(currentDayProvider);
  final medsAsync = ref.watch(medicinesProvider);
  final logsAsync = ref.watch(medicineLogsInRangeProvider(DateRange.day(today)));
  final now = ref.watch(minuteClockProvider).dataOrNull ?? DateTime.now();
  if (medsAsync.hasError) return AsyncError(medsAsync.error!, medsAsync.stackTrace ?? StackTrace.current);
  final meds = medsAsync.dataOrNull;
  final logs = logsAsync.dataOrNull;
  if (meds == null || logs == null) return const AsyncLoading();
  return AsyncData(MedicineSchedule.dosesOn(today, meds, logs, now: now));
});
