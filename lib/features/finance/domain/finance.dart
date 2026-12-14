enum TransactionKind { expense, income }

class FinanceCategory {
  const FinanceCategory(this.key, this.label, this.kind, this.color);

  final String key;
  final String label;
  final TransactionKind kind;
  final int color;
}

abstract final class FinanceCategories {
  static const expense = <FinanceCategory>[
    FinanceCategory('food', 'Food & dining', TransactionKind.expense, 0xFFFB923C),
    FinanceCategory('groceries', 'Groceries', TransactionKind.expense, 0xFF84CC16),
    FinanceCategory('transport', 'Transport', TransactionKind.expense, 0xFF38BDF8),
    FinanceCategory('shopping', 'Shopping', TransactionKind.expense, 0xFFF472B6),
    FinanceCategory('bills', 'Bills & utilities', TransactionKind.expense, 0xFFFBBF24),
    FinanceCategory('health', 'Health', TransactionKind.expense, 0xFF34D399),
    FinanceCategory('entertainment', 'Entertainment', TransactionKind.expense, 0xFF9B7BFF),
    FinanceCategory('education', 'Education', TransactionKind.expense, 0xFF6C7CFF),
    FinanceCategory('travel', 'Travel', TransactionKind.expense, 0xFF2DD4BF),
    FinanceCategory('other', 'Other', TransactionKind.expense, 0xFF94A3B8),
  ];

  static const income = <FinanceCategory>[
    FinanceCategory('salary', 'Salary', TransactionKind.income, 0xFF34D399),
    FinanceCategory('freelance', 'Freelance', TransactionKind.income, 0xFF2DD4BF),
    FinanceCategory('investment', 'Investments', TransactionKind.income, 0xFF6C7CFF),
    FinanceCategory('gift', 'Gifts', TransactionKind.income, 0xFFF472B6),
    FinanceCategory('other_income', 'Other income', TransactionKind.income, 0xFF94A3B8),
  ];

  static List<FinanceCategory> forKind(TransactionKind kind) =>
      kind == TransactionKind.expense ? expense : income;

  static FinanceCategory of(String key) {
    for (final c in [...expense, ...income]) {
      if (c.key == key) return c;
    }
    return expense.last;
  }
}

class MoneyTransaction {
  const MoneyTransaction({
    required this.id,
    required this.kind,
    required this.amountMinor,
    required this.category,
    this.note,
    this.paymentMethod,
    required this.occurredAt,
  });

  final String id;
  final TransactionKind kind;

  /// Positive amount in minor units (paise / cents).
  final int amountMinor;
  final String category;
  final String? note;
  final String? paymentMethod;
  final DateTime occurredAt;

  bool get isExpense => kind == TransactionKind.expense;
}

class FinanceSummary {
  const FinanceSummary({
    required this.spentMinor,
    required this.incomeMinor,
    required this.spentByCategory,
  });

  factory FinanceSummary.of(Iterable<MoneyTransaction> txs) {
    var spent = 0, income = 0;
    final byCat = <String, int>{};
    for (final t in txs) {
      if (t.isExpense) {
        spent += t.amountMinor;
        byCat[t.category] = (byCat[t.category] ?? 0) + t.amountMinor;
      } else {
        income += t.amountMinor;
      }
    }
    return FinanceSummary(spentMinor: spent, incomeMinor: income, spentByCategory: byCat);
  }

  final int spentMinor;
  final int incomeMinor;
  final Map<String, int> spentByCategory;

  int get netMinor => incomeMinor - spentMinor;

  /// Categories sorted by spend, largest first.
  List<MapEntry<String, int>> get topCategories =>
      spentByCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

abstract interface class FinanceRepository {
  Stream<List<MoneyTransaction>> watchBetween(DateTime start, DateTime end);

  Future<void> save(MoneyTransaction tx);

  Future<void> delete(String id);
}
