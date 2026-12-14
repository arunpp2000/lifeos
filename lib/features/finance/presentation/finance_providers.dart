import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/states.dart';
import '../../settings/presentation/settings_controller.dart';
import '../data/drift_finance_repository.dart';
import '../domain/finance.dart';

final financeRepositoryProvider = Provider<FinanceRepository>(
  (ref) => DriftFinanceRepository(ref.watch(databaseProvider)),
);

final transactionsInRangeProvider = StreamProvider.family<List<MoneyTransaction>, DateRange>(
  (ref, r) => ref.watch(financeRepositoryProvider).watchBetween(r.start, r.end),
);

final moneyFormatterProvider = Provider<MoneyFormatter>(
  (ref) => MoneyFormatter(ref.watch(settingsProvider.select((s) => s.currencyCode))),
);

final todaySummaryProvider = Provider<FinanceSummary>((ref) {
  final today = ref.watch(currentDayProvider);
  final txs = ref.watch(transactionsInRangeProvider(DateRange.day(today))).dataOrNull ?? const [];
  return FinanceSummary.of(txs);
});

final monthSummaryProvider = Provider<FinanceSummary>((ref) {
  final today = ref.watch(currentDayProvider);
  final txs = ref.watch(transactionsInRangeProvider(DateRange.month(today))).dataOrNull ?? const [];
  return FinanceSummary.of(txs);
});

extension FinanceCategoryUi on FinanceCategory {
  Color get uiColor => Color(color);

  IconData get icon => switch (key) {
        'food' => Icons.restaurant_rounded,
        'groceries' => Icons.local_grocery_store_rounded,
        'transport' => Icons.directions_car_rounded,
        'shopping' => Icons.shopping_bag_rounded,
        'bills' => Icons.receipt_long_rounded,
        'health' => Icons.local_hospital_rounded,
        'entertainment' => Icons.movie_rounded,
        'education' => Icons.school_rounded,
        'travel' => Icons.flight_rounded,
        'salary' => Icons.payments_rounded,
        'freelance' => Icons.laptop_mac_rounded,
        'investment' => Icons.trending_up_rounded,
        'gift' => Icons.card_giftcard_rounded,
        _ => Icons.more_horiz_rounded,
      };
}
