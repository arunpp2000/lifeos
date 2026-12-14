import '../../../core/domain/reminder_scheduler.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/ids.dart';

class Medicine {
  const Medicine({
    required this.id,
    required this.name,
    this.dosage = '',
    this.instructions,
    required this.times,
    required this.startDate,
    this.endDate,
    this.isActive = true,
    this.stock,
    required this.color,
  });

  final String id;
  final String name;
  final String dosage;
  final String? instructions;

  /// Minutes after midnight, sorted.
  final List<int> times;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isActive;
  final int? stock;
  final int color;

  bool get isLowStock => stock != null && stock! <= lowStockThreshold;

  static const lowStockThreshold = 5;

  bool isActiveOn(DateTime day) {
    final d = Dates.dateOnly(day);
    if (!isActive) return false;
    if (d.isBefore(Dates.dateOnly(startDate))) return false;
    if (endDate != null && d.isAfter(Dates.dateOnly(endDate!))) return false;
    return true;
  }

  Medicine copyWith({int? stock, bool? isActive}) => Medicine(
        id: id,
        name: name,
        dosage: dosage,
        instructions: instructions,
        times: times,
        startDate: startDate,
        endDate: endDate,
        isActive: isActive ?? this.isActive,
        stock: stock ?? this.stock,
        color: color,
      );

  static List<int> parseTimes(String raw) =>
      raw.split(',').map((s) => int.tryParse(s.trim())).whereType<int>().toList()..sort();

  static String encodeTimes(List<int> times) => (times.toSet().toList()..sort()).join(',');
}

enum DoseStatus { pending, taken, skipped, missed }

class MedicineLog {
  const MedicineLog({
    required this.id,
    required this.medicineId,
    required this.scheduledAt,
    required this.status,
    required this.actedAt,
  });

  final String id;
  final String medicineId;
  final DateTime scheduledAt;
  final DoseStatus status;
  final DateTime actedAt;
}

class MedicineDose {
  const MedicineDose({required this.medicine, required this.scheduledAt, required this.status, this.log});

  final Medicine medicine;
  final DateTime scheduledAt;
  final DoseStatus status;
  final MedicineLog? log;

  int get minuteOfDay => Dates.minuteOfDay(scheduledAt);
}

abstract final class MedicineSchedule {
  /// Doses become "missed" this long after their scheduled time.
  static const missedAfter = Duration(hours: 2);

  static String logId(String medicineId, DateTime scheduledAt) =>
      '${medicineId}_${Dates.dayKey(scheduledAt)}_${Dates.minuteOfDay(scheduledAt)}';

  static List<MedicineDose> dosesOn(
    DateTime day,
    List<Medicine> medicines,
    List<MedicineLog> logs, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final byId = {for (final l in logs) l.id: l};
    final doses = <MedicineDose>[];
    for (final m in medicines) {
      if (!m.isActiveOn(day)) continue;
      for (final minute in m.times) {
        final at = Dates.atMinuteOfDay(day, minute);
        final log = byId[logId(m.id, at)];
        final status = log?.status ??
            (current.isAfter(at.add(missedAfter)) ? DoseStatus.missed : DoseStatus.pending);
        doses.add(MedicineDose(medicine: m, scheduledAt: at, status: status, log: log));
      }
    }
    doses.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return doses;
  }
}

abstract interface class MedicineRepository {
  Stream<List<Medicine>> watchMedicines();

  Stream<List<MedicineLog>> watchLogs(DateTime start, DateTime end);

  Future<Medicine?> getMedicine(String id);

  Future<List<Medicine>> getMedicines();

  Future<void> saveMedicine(Medicine medicine);

  Future<void> deleteMedicine(String id);

  Future<void> logDose(String medicineId, DateTime scheduledAt, DoseStatus status);

  Future<void> clearDose(String medicineId, DateTime scheduledAt);
}

class MedicineUseCases {
  MedicineUseCases(this._repo, this._reminders);

  final MedicineRepository _repo;
  final ReminderScheduler _reminders;

  static int notificationId(String medicineId, int minute) => Ids.notificationId('med:$medicineId:$minute');
  static int lowStockNotificationId(String medicineId) => Ids.notificationId('med-stock:$medicineId');

  Future<void> save(Medicine medicine) async {
    final previous = await _repo.getMedicine(medicine.id);
    if (previous != null) await cancelReminders(previous);
    await _repo.saveMedicine(medicine);
    await scheduleReminders(medicine);
  }

  Future<void> delete(Medicine medicine) async {
    await cancelReminders(medicine);
    await _repo.deleteMedicine(medicine.id);
  }

  Future<void> take(MedicineDose dose) async {
    await _repo.logDose(dose.medicine.id, dose.scheduledAt, DoseStatus.taken);
    final stock = dose.medicine.stock;
    if (stock != null && dose.log?.status != DoseStatus.taken) {
      final next = (stock - 1).clamp(0, 1 << 30).toInt();
      await _repo.saveMedicine(dose.medicine.copyWith(stock: next));
      if (next <= Medicine.lowStockThreshold) {
        await _reminders.showNow(
          id: lowStockNotificationId(dose.medicine.id),
          title: 'Running low on ${dose.medicine.name}',
          body: next == 0 ? 'You are out of stock. Time to refill.' : '$next doses left. Plan a refill soon.',
          channel: ReminderChannel.medicine,
          payload: '/medicine',
        );
      }
    }
  }

  Future<void> skip(MedicineDose dose) =>
      _repo.logDose(dose.medicine.id, dose.scheduledAt, DoseStatus.skipped);

  Future<void> undo(MedicineDose dose) async {
    await _repo.clearDose(dose.medicine.id, dose.scheduledAt);
    final stock = dose.medicine.stock;
    if (stock != null && dose.log?.status == DoseStatus.taken) {
      await _repo.saveMedicine(dose.medicine.copyWith(stock: stock + 1));
    }
  }

  Future<void> scheduleReminders(Medicine m) async {
    final today = Dates.today();
    if (!m.isActive) return;
    if (m.endDate != null && Dates.dateOnly(m.endDate!).isBefore(today)) return;
    for (final minute in m.times) {
      await _reminders.scheduleDaily(
        id: notificationId(m.id, minute),
        title: 'Time for ${m.name}',
        body: [if (m.dosage.isNotEmpty) m.dosage, if (m.instructions != null) m.instructions!].join(' · ').ifEmpty('Tap to mark as taken'),
        minuteOfDay: minute,
        channel: ReminderChannel.medicine,
        payload: '/medicine',
      );
    }
  }

  Future<void> cancelReminders(Medicine m) async {
    for (final minute in m.times) {
      await _reminders.cancel(notificationId(m.id, minute));
    }
  }

  /// Cancels reminders for courses that ended (called by the daily background job).
  Future<void> cleanupEndedCourses() async {
    final today = Dates.today();
    for (final m in await _repo.getMedicines()) {
      if (m.endDate != null && Dates.dateOnly(m.endDate!).isBefore(today)) {
        await cancelReminders(m);
      }
    }
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
