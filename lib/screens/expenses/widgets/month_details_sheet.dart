import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_format.dart';
import '../../../models/expense_transaction.dart';
import '../../../providers/expenses_providers.dart';

Future<void> showMonthDetailsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const MonthDetailsSheet(),
  );
}

class MonthDetailsSheet extends ConsumerWidget {
  const MonthDetailsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isCurrent = ref.watch(isCurrentMonthSelectedProvider);
    final monthKey = ref.watch(selectedMonthKeyProvider);
    final monthDisplay = AppDateUtils.formatMonthTitle(monthKey);

    final double allowance;
    final double spent;
    final double received;
    final double safePace;

    if (isCurrent) {
      final settings = ref.watch(expenseSettingsProvider).value;
      allowance = settings?.monthlyAllowance ?? 0.0;
      spent = ref.watch(currentMonthSpentProvider);
      received = ref.watch(currentMonthReceivedProvider);
      safePace = ref.watch(currentMonthDailySafeSpendProvider);
    } else {
      final summary = ref.watch(summaryForSelectedMonthProvider);
      allowance = summary?.allowance ?? 0.0;
      spent = summary?.spent ?? 0.0;
      received = summary?.received ?? 0.0;
      safePace = 0.0;
    }

    final txs = ref.watch(transactionsForSelectedMonthProvider);
    final spentTxs = txs
        .where((t) => (t.txType == 'spent' && t.isDebit) || t.isCreditPayment)
        .toList();
    final goalTxs = txs.where((t) => t.txType == 'goal_in').toList();
    final movedToGoals =
        goalTxs.fold<double>(0.0, (sum, t) => sum + t.amount);

    // Compute weekly spend (Week 1: 1-7, Week 2: 8-14, Week 3: 15-21, Week 4: 22-28, Week 5: 29+)
    final now = DateTime.now();
    final parsed = AppDateUtils.parseMonthKey(monthKey);
    final daysInMonth = DateTime(parsed.year, parsed.month + 1, 0).day;
    final numWeeks = daysInMonth > 28 ? 5 : 4;
    final weeklyTotals = List<double>.filled(numWeeks, 0.0);

    for (final tx in spentTxs) {
      final day = tx.txDate.day;
      final weekIdx = ((day - 1) ~/ 7).clamp(0, numWeeks - 1);
      weeklyTotals[weekIdx] += tx.amount;
    }

    final currentWeekIdx = isCurrent ? ((now.day - 1) ~/ 7).clamp(0, numWeeks - 1) : -1;
    final maxWeekly = weeklyTotals.fold<double>(0.0, math.max);

    // Top 3 expenses
    final top3 = List<ExpenseTransaction>.from(spentTxs)
      ..sort((a, b) => b.amount.compareTo(a.amount));
    final topExpenses = top3.take(3).toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
        maxWidth: 560,
      ),
      margin: EdgeInsets.only(
        left: MediaQuery.of(context).size.width > 600
            ? (MediaQuery.of(context).size.width - 560) / 2
            : 0,
        right: MediaQuery.of(context).size.width > 600
            ? (MediaQuery.of(context).size.width - 560) / 2
            : 0,
      ),
      decoration: BoxDecoration(
        color: palette.cardRaised,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: palette.border, width: 1.0),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Month details',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        monthDisplay,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 16),

              // 1. Weekly Spending Bar Chart
              Text(
                'WEEKLY SPENDING',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 100,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(numWeeks, (i) {
                    final isCur = i == currentWeekIdx;
                    final amt = weeklyTotals[i];
                    final fillFrac = maxWeekly > 0 ? (amt / maxWeekly).clamp(0.06, 1.0) : 0.06;

                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              MoneyFormat.formatCompact(amt),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isCur ? FontWeight.w700 : FontWeight.w500,
                                color: isCur ? palette.dataSpent : palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: fillFrac,
                                  widthFactor: 0.8,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isCur
                                          ? palette.dataSpent
                                          : palette.border.withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(6),
                                      border: isCur
                                          ? Border.all(
                                              color: palette.textPrimary,
                                              width: 1.0,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Wk ${i + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isCur ? FontWeight.w700 : FontWeight.w500,
                                color: isCur ? palette.textPrimary : palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),

              const SizedBox(height: 18),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 14),

              // 2. Metrics 2x2 Grid
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Allowance',
                      value: AppDateUtils.formatCurrency(allowance),
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Spent',
                      value: AppDateUtils.formatCurrency(spent),
                      color: palette.dataSpent,
                      palette: palette,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Moved to goals',
                      value: AppDateUtils.formatCurrency(movedToGoals),
                      color: palette.dataGoal,
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricTile(
                      label: isCurrent ? 'Safe pace' : 'Received',
                      value: isCurrent
                          ? '${AppDateUtils.formatCurrency(safePace)}/day'
                          : AppDateUtils.formatCurrency(received),
                      color: isCurrent ? palette.dataLeft : palette.textPrimary,
                      palette: palette,
                    ),
                  ),
                ],
              ),

              // 3. Top 3 Expenses of the month
              if (topExpenses.isNotEmpty) ...[
                const SizedBox(height: 18),
                Divider(height: 1, color: palette.border),
                const SizedBox(height: 12),
                Text(
                  'TOP EXPENSES THIS MONTH',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.textSecondary,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 8),
                ...topExpenses.map((tx) {
                  final catColor = palette.categoryColor(tx.category);
                  return InkWell(
                    onTap: () {
                      ref.read(ledgerCategoryFilterProvider.notifier).setFilter(tx.category);
                      Navigator.of(context).pop();
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 4.0),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: catColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tx.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${tx.category} • ${AppDateUtils.formatDate(tx.txDate)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            AppDateUtils.formatCurrency(tx.amount),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    Color? color,
    required AppPalette palette,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: palette.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color ?? palette.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
