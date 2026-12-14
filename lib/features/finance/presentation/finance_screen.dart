import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/widgets.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';

class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  DateTime _month = Dates.startOfMonth(DateTime.now());

  void _shiftMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  Future<void> _editBudget(int currentMinor) async {
    final money = ref.read(moneyFormatterProvider);
    final value = await showInputDialog(
      context,
      title: 'Monthly budget',
      hint: 'Leave empty for no budget',
      initialValue: currentMinor == 0 ? '' : (currentMinor / 100).toStringAsFixed(0),
      suffix: money.symbol,
      numeric: true,
      decimal: true,
    );
    if (value == null) return;
    final minor = value.isEmpty ? 0 : MoneyFormatter.parseToMinor(value);
    if (minor == null) return;
    await ref.read(settingsProvider.notifier).save((s) => s.copyWith(monthlyBudgetMinor: minor));
  }

  @override
  Widget build(BuildContext context) {
    final range = DateRange.month(_month);
    final txsAsync = ref.watch(transactionsInRangeProvider(range));
    final money = ref.watch(moneyFormatterProvider);
    final budget = ref.watch(settingsProvider.select((s) => s.monthlyBudgetMinor));
    final isCurrentMonth = Dates.isSameDay(_month, Dates.startOfMonth(DateTime.now()));

    return Scaffold(
      appBar: AppBar(title: const Text('Finance')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'finance-fab',
        onPressed: () => showTransactionSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add'),
      ),
      body: AsyncValueView<List<MoneyTransaction>>(
        value: txsAsync,
        data: (txs) {
          final summary = FinanceSummary.of(txs);
          final budgetRatio = budget == 0 ? 0.0 : summary.spentMinor / budget;
          final top = summary.topCategories;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            children: [
              Row(
                children: [
                  IconButton(icon: const Icon(Icons.chevron_left_rounded), onPressed: () => _shiftMonth(-1)),
                  Expanded(
                    child: Text(Fmt.monthYear(_month), textAlign: TextAlign.center, style: context.textTheme.titleMedium),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: isCurrentMonth ? null : () => _shiftMonth(1),
                  ),
                ],
              ),
              gap8,
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Spent', style: context.textTheme.labelMedium),
                    gap4,
                    Text(money.format(summary.spentMinor), style: context.textTheme.headlineMedium),
                    gap16,
                    Row(
                      children: [
                        Expanded(
                          child: StatTile(
                            value: money.compact(summary.incomeMinor),
                            label: 'Income',
                            color: AppColors.success,
                            icon: Icons.south_west_rounded,
                          ),
                        ),
                        Expanded(
                          child: StatTile(
                            value: money.compact(summary.netMinor.abs()),
                            label: summary.netMinor >= 0 ? 'Saved' : 'Overspent',
                            color: summary.netMinor >= 0 ? AppColors.success : AppColors.error,
                            icon: summary.netMinor >= 0 ? Icons.savings_rounded : Icons.trending_down_rounded,
                          ),
                        ),
                      ],
                    ),
                    gap20,
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            budget == 0
                                ? 'No monthly budget set'
                                : '${money.format(summary.spentMinor)} of ${money.format(budget)} budget',
                            style: context.textTheme.bodySmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _editBudget(budget),
                          child: Text(budget == 0 ? 'Set budget' : 'Edit'),
                        ),
                      ],
                    ),
                    if (budget > 0)
                      AnimatedProgressBar(
                        value: budgetRatio,
                        color: budgetRatio >= 1
                            ? AppColors.error
                            : budgetRatio >= 0.8
                                ? AppColors.warning
                                : AppColors.finance,
                      ),
                  ],
                ),
              ),
              if (top.isNotEmpty) ...[
                gap16,
                DashboardCard(
                  title: 'Where it went',
                  icon: Icons.donut_large_rounded,
                  accent: AppColors.finance,
                  child: Row(
                    children: [
                      CustomPieChart(
                        size: 132,
                        segments: [
                          for (final e in top)
                            PieSegment(
                              label: FinanceCategories.of(e.key).label,
                              value: e.value.toDouble(),
                              color: FinanceCategories.of(e.key).uiColor,
                            ),
                        ],
                        centerTitle: '${top.length}',
                        centerSubtitle: top.length == 1 ? 'category' : 'categories',
                      ),
                      gap20,
                      Expanded(
                        child: Column(
                          children: [
                            for (final e in top.take(5))
                              ChartLegendItem(
                                color: FinanceCategories.of(e.key).uiColor,
                                label: FinanceCategories.of(e.key).label,
                                value: Fmt.percent(summary.spentMinor == 0 ? 0 : e.value / summary.spentMinor),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              gap24,
              const SectionHeader(title: 'Transactions'),
              if (txs.isEmpty)
                AppCard(
                  child: EmptyStateWidget(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'No transactions',
                    message: isCurrentMonth
                        ? 'Log expenses as they happen to see where your money goes.'
                        : 'Nothing recorded in ${Fmt.monthYear(_month)}.',
                    accent: AppColors.finance,
                    compact: true,
                  ),
                )
              else
                ..._grouped(context, txs, money),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _grouped(BuildContext context, List<MoneyTransaction> txs, MoneyFormatter money) {
    final widgets = <Widget>[];
    DateTime? current;
    var group = <MoneyTransaction>[];

    void flush() {
      if (group.isEmpty) return;
      final day = current!;
      final spent = group.where((t) => t.isExpense).fold<int>(0, (s, t) => s + t.amountMinor);
      final items = [...group];
      widgets.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Row(
          children: [
            Expanded(child: Text(Fmt.relativeDay(day), style: context.textTheme.labelMedium)),
            if (spent > 0) Text('−${money.format(spent)}', style: context.textTheme.labelMedium),
          ],
        ),
      ));
      widgets.add(AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(children: [for (final t in items) _TransactionRow(tx: t, money: money)]),
      ));
      widgets.add(gap8);
      group = [];
    }

    for (final t in txs) {
      final day = Dates.dateOnly(t.occurredAt);
      if (!Dates.isSameDay(current, day)) {
        flush();
        current = day;
      }
      group.add(t);
    }
    flush();
    return widgets;
  }
}

class _TransactionRow extends ConsumerWidget {
  const _TransactionRow({required this.tx, required this.money});

  final MoneyTransaction tx;
  final MoneyFormatter money;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cat = FinanceCategories.of(tx.category);
    return NotificationTile(
      icon: cat.icon,
      accent: cat.uiColor,
      title: tx.note?.isNotEmpty == true ? tx.note! : cat.label,
      subtitle: [cat.label, Fmt.time(tx.occurredAt), if (tx.paymentMethod != null) tx.paymentMethod!].join(' · '),
      onTap: () => showTransactionSheet(context, existing: tx),
      trailing: Text(
        '${tx.isExpense ? '−' : '+'}${money.format(tx.amountMinor)}',
        style: context.textTheme.titleSmall?.copyWith(
          color: tx.isExpense ? context.palette.textPrimary : AppColors.success,
        ),
      ),
    );
  }
}

/// Add / edit transaction sheet. Also used by the dashboard quick-add.
Future<void> showTransactionSheet(BuildContext context, {MoneyTransaction? existing}) {
  return showAppSheet<void>(context, (_) => _TransactionSheet(existing: existing));
}

class _TransactionSheet extends ConsumerStatefulWidget {
  const _TransactionSheet({this.existing});

  final MoneyTransaction? existing;

  @override
  ConsumerState<_TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<_TransactionSheet> {
  late TransactionKind _kind = widget.existing?.kind ?? TransactionKind.expense;
  late String _category = widget.existing?.category ?? 'food';
  late final _amount = TextEditingController(
    text: widget.existing == null ? '' : (widget.existing!.amountMinor / 100).toStringAsFixed(2),
  );
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late DateTime _day = Dates.dateOnly(widget.existing?.occurredAt ?? DateTime.now());
  late String? _method = widget.existing?.paymentMethod;
  bool _saving = false;

  static const _methods = ['Cash', 'Card', 'UPI', 'Bank'];

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final minor = MoneyFormatter.parseToMinor(_amount.text);
    if (minor == null || minor <= 0) {
      showAppSnack(context, 'Enter an amount');
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now();
    final existing = widget.existing;
    final occurredAt = existing != null && Dates.isSameDay(existing.occurredAt, _day)
        ? existing.occurredAt
        : Dates.isSameDay(_day, now)
            ? now
            : DateTime(_day.year, _day.month, _day.day, 12);
    final note = _note.text.trim();
    await ref.read(financeRepositoryProvider).save(
          MoneyTransaction(
            id: existing?.id ?? Ids.newId(),
            kind: _kind,
            amountMinor: minor,
            category: _category,
            note: note.isEmpty ? null : note,
            paymentMethod: _method,
            occurredAt: occurredAt,
          ),
        );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    await ref.read(financeRepositoryProvider).delete(existing.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final money = ref.watch(moneyFormatterProvider);
    final categories = FinanceCategories.forKind(_kind);
    final accent = _kind == TransactionKind.expense ? AppColors.finance : AppColors.success;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.existing == null ? 'New transaction' : 'Edit transaction',
                    style: context.textTheme.titleLarge,
                  ),
                ),
                if (widget.existing != null)
                  IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                    onPressed: _delete,
                  ),
              ],
            ),
            gap16,
            PillSelector<TransactionKind>(
              options: TransactionKind.values,
              selected: _kind,
              labelOf: (k) => k == TransactionKind.expense ? 'Expense' : 'Income',
              colorOf: (k) => k == TransactionKind.expense ? AppColors.finance : AppColors.success,
              onChanged: (k) => setState(() {
                _kind = k;
                _category = FinanceCategories.forKind(k).first.key;
              }),
            ),
            gap16,
            TextField(
              controller: _amount,
              autofocus: widget.existing == null,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              style: context.textTheme.headlineMedium,
              decoration: InputDecoration(
                hintText: '0.00',
                prefixText: '${money.symbol} ',
                prefixStyle: context.textTheme.headlineMedium?.copyWith(color: context.palette.textTertiary),
              ),
            ),
            gap20,
            const FieldLabel('Category'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in categories)
                  Pill(
                    label: c.label,
                    icon: c.icon,
                    color: c.uiColor,
                    selected: _category == c.key,
                    onTap: () => setState(() => _category = c.key),
                  ),
              ],
            ),
            gap20,
            CustomTextField(controller: _note, hint: 'Note (optional)', prefixIcon: Icons.edit_note_rounded),
            gap12,
            Row(
              children: [
                Expanded(
                  child: DateSelector(
                    label: 'Date',
                    selected: _day,
                    allowClear: false,
                    lastDate: Dates.today(),
                    onChanged: (d) => setState(() => _day = d ?? Dates.today()),
                  ),
                ),
              ],
            ),
            gap16,
            const FieldLabel('Paid with'),
            Wrap(
              spacing: 8,
              children: [
                for (final m in _methods)
                  Pill(
                    label: m,
                    selected: _method == m,
                    onTap: () => setState(() => _method = _method == m ? null : m),
                  ),
              ],
            ),
            gap24,
            PrimaryButton(
              label: 'Save',
              icon: Icons.check_rounded,
              color: accent,
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
