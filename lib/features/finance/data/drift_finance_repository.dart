import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/finance.dart';

class DriftFinanceRepository implements FinanceRepository {
  DriftFinanceRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<MoneyTransaction>> watchBetween(DateTime start, DateTime end) {
    return (_db.select(_db.moneyTransactions)
          ..where((t) =>
              t.isDeleted.equals(false) &
              t.occurredAt.isBiggerOrEqualValue(start) &
              t.occurredAt.isSmallerThanValue(end))
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
        .watch()
        .map((rows) => [
              for (final r in rows)
                MoneyTransaction(
                  id: r.id,
                  kind: r.kind == 'income' ? TransactionKind.income : TransactionKind.expense,
                  amountMinor: r.amountMinor,
                  category: r.category,
                  note: r.note,
                  paymentMethod: r.paymentMethod,
                  occurredAt: r.occurredAt,
                ),
            ]);
  }

  @override
  Future<void> save(MoneyTransaction tx) async {
    final now = DateTime.now();
    await _db.into(_db.moneyTransactions).insertOnConflictUpdate(
          MoneyTransactionsCompanion(
            id: Value(tx.id),
            kind: Value(tx.kind.name),
            amountMinor: Value(tx.amountMinor),
            category: Value(tx.category),
            note: Value(tx.note),
            paymentMethod: Value(tx.paymentMethod),
            occurredAt: Value(tx.occurredAt),
            createdAt: Value(now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
  }

  @override
  Future<void> delete(String id) async {
    await (_db.update(_db.moneyTransactions)..where((t) => t.id.equals(id))).write(
      MoneyTransactionsCompanion(isDeleted: const Value(true), updatedAt: Value(DateTime.now())),
    );
  }
}
