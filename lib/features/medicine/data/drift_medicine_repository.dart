import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/medicine.dart';

extension on MedicineRow {
  Medicine toEntity() => Medicine(
        id: id,
        name: name,
        dosage: dosage,
        instructions: instructions,
        times: Medicine.parseTimes(times),
        startDate: startDate,
        endDate: endDate,
        isActive: isActive,
        stock: stock,
        color: color,
      );
}

extension on MedicineLogRow {
  MedicineLog toEntity() => MedicineLog(
        id: id,
        medicineId: medicineId,
        scheduledAt: scheduledAt,
        status: status == 'skipped' ? DoseStatus.skipped : DoseStatus.taken,
        actedAt: actedAt,
      );
}

class DriftMedicineRepository implements MedicineRepository {
  DriftMedicineRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Medicine>> watchMedicines() {
    return (_db.select(_db.medicines)
          ..where((m) => m.isDeleted.equals(false))
          ..orderBy([(m) => OrderingTerm.desc(m.isActive), (m) => OrderingTerm.asc(m.name)]))
        .watch()
        .map((rows) => rows.map((r) => r.toEntity()).toList());
  }

  @override
  Future<List<Medicine>> getMedicines() async {
    final rows = await (_db.select(_db.medicines)..where((m) => m.isDeleted.equals(false))).get();
    return rows.map((r) => r.toEntity()).toList();
  }

  @override
  Stream<List<MedicineLog>> watchLogs(DateTime start, DateTime end) {
    return (_db.select(_db.medicineLogs)
          ..where((l) =>
              l.isDeleted.equals(false) &
              l.scheduledAt.isBiggerOrEqualValue(start) &
              l.scheduledAt.isSmallerThanValue(end)))
        .watch()
        .map((rows) => rows.map((r) => r.toEntity()).toList());
  }

  @override
  Future<Medicine?> getMedicine(String id) async {
    final row = await (_db.select(_db.medicines)..where((m) => m.id.equals(id))).getSingleOrNull();
    return row == null || row.isDeleted ? null : row.toEntity();
  }

  @override
  Future<void> saveMedicine(Medicine m) async {
    final now = DateTime.now();
    await _db.into(_db.medicines).insertOnConflictUpdate(
          MedicinesCompanion(
            id: Value(m.id),
            name: Value(m.name),
            dosage: Value(m.dosage),
            instructions: Value(m.instructions),
            times: Value(Medicine.encodeTimes(m.times)),
            startDate: Value(m.startDate),
            endDate: Value(m.endDate),
            isActive: Value(m.isActive),
            stock: Value(m.stock),
            color: Value(m.color),
            createdAt: Value(now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
  }

  @override
  Future<void> deleteMedicine(String id) async {
    await (_db.update(_db.medicines)..where((m) => m.id.equals(id)))
        .write(MedicinesCompanion(isDeleted: const Value(true), updatedAt: Value(DateTime.now())));
  }

  @override
  Future<void> logDose(String medicineId, DateTime scheduledAt, DoseStatus status) async {
    final now = DateTime.now();
    await _db.into(_db.medicineLogs).insertOnConflictUpdate(
          MedicineLogsCompanion(
            id: Value(MedicineSchedule.logId(medicineId, scheduledAt)),
            medicineId: Value(medicineId),
            scheduledAt: Value(scheduledAt),
            status: Value(status == DoseStatus.skipped ? 'skipped' : 'taken'),
            actedAt: Value(now),
            createdAt: Value(now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
  }

  @override
  Future<void> clearDose(String medicineId, DateTime scheduledAt) async {
    await (_db.update(_db.medicineLogs)
          ..where((l) => l.id.equals(MedicineSchedule.logId(medicineId, scheduledAt))))
        .write(MedicineLogsCompanion(isDeleted: const Value(true), updatedAt: Value(DateTime.now())));
  }
}
