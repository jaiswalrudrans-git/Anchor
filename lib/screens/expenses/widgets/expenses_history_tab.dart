import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/theme.dart';
import '../../../core/utils/credit_math.dart';
import '../../../core/utils/date_utils.dart';
import '../../../models/expense_month_summary.dart';
import '../../../models/expense_transaction.dart';
import '../../../providers/expenses_providers.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/empty_state.dart';
import 'deck_cards/card_progress_ring.dart';

/// Permanent month-by-month history tab listing all closed months.
/// Tapping any month navigates to its full itemized ledger (read-only).
class ExpensesHistoryTab extends ConsumerWidget {
  final void Function(String monthKey)? onMonthTapped;

  const ExpensesHistoryTab({super.key, this.onMonthTapped});

  Widget _buildSummaryCard(
    BuildContext context,
    WidgetRef ref,
    ExpenseMonthSummary summary,
    List<ExpenseTransaction> allTxs,
  ) {
    final palette = context.palette;
    final progress = summary.allowance > 0
        ? (summary.spent / summary.allowance).clamp(0.0, 1.0)
        : 0.0;
    final pct = summary.allowance > 0
        ? (summary.spent / summary.allowance * 100).toInt()
        : 0;

    final creditStats = CreditMath.computeMonthStats(allTxs, summary.month);
    final hasSnapshotCredit = summary.creditTaken > 0 ||
        summary.creditRepaid > 0 ||
        summary.creditOwedEnd.abs() > 0.005;
    final creditTaken =
        creditStats.hasActivity ? creditStats.creditTaken : summary.creditTaken;
    final creditRepaid =
        creditStats.hasActivity ? creditStats.creditRepaid : summary.creditRepaid;
    final creditOwedEnd =
        creditStats.hasActivity ? creditStats.outstanding : summary.creditOwedEnd;
    final showCreditRows = creditStats.hasActivity || hasSnapshotCredit;

    return Container(
      key: ValueKey('history_month_card_${summary.month}'),
      margin: const EdgeInsets.only(bottom: 12.0),
      child: AppCard(
        onTap: () {
          ref.read(selectedMonthKeyProvider.notifier).select(summary.month);
          onMonthTapped?.call(summary.month);
        },
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top: Month title and mini ring with percent
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppDateUtils.formatMonthTitle(summary.month),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Row(
                      children: [
                        Text(
                          'View ledger',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 4.0),
                        Icon(
                          Icons.chevron_right,
                          size: 14,
                          color: palette.textSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
                CardProgressRing(
                  progress: progress,
                  size: 44.0,
                  strokeWidth: 4.5,
                  trackColor: palette.border,
                  progressColor: palette.accent,
                  semanticLabel: '$pct percent of budget spent',
                  centerChild: Text(
                    '$pct%',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14.0),
            Divider(height: 1, color: palette.border),
            const SizedBox(height: 12.0),

            // Stat rows: Spent, Received, To goals, Moved to General savings
            Row(
              children: [
                Expanded(
                  child: _buildMetricItem(
                    'Spent',
                    AppDateUtils.formatCurrency(summary.spent),
                    palette: palette,
                  ),
                ),
                Expanded(
                  child: _buildMetricItem(
                    'Received',
                    AppDateUtils.formatCurrency(summary.received),
                    palette: palette,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10.0),
            Row(
              children: [
                Expanded(
                  child: _buildMetricItem(
                    'To goals',
                    AppDateUtils.formatCurrency(summary.saved),
                    palette: palette,
                  ),
                ),
                Expanded(
                  child: _buildMetricItem(
                    'Moved to General savings',
                    AppDateUtils.formatCurrency(summary.carriedToSavings),
                    isProminent: true,
                    palette: palette,
                  ),
                ),
              ],
            ),
            if (showCreditRows) ...[
              const SizedBox(height: 10.0),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 10.0),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricItem(
                      'Credit taken',
                      AppDateUtils.formatCurrency(creditTaken),
                      palette: palette,
                    ),
                  ),
                  Expanded(
                    child: _buildMetricItem(
                      'Credit paid',
                      AppDateUtils.formatCurrency(creditRepaid),
                      palette: palette,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8.0),
              _buildMetricItem(
                'Still owed at month end',
                creditOwedEnd < -0.005
                    ? '${AppDateUtils.formatCurrency(-creditOwedEnd)} ahead'
                    : AppDateUtils.formatCurrency(creditOwedEnd < 0 ? 0 : creditOwedEnd),
                valueColor: creditOwedEnd > 0.005
                    ? palette.dataSpent
                    : palette.dataLeft,
                palette: palette,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMetricItem(
    String label,
    String value, {
    bool isProminent = false,
    Color? valueColor,
    required AppPalette palette,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
            letterSpacing: 0.2,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isProminent ? FontWeight.w700 : FontWeight.w600,
            color: valueColor ??
                (isProminent ? palette.accent : palette.textPrimary),
            letterSpacing: -0.2,
            fontFeatures: AppTypography.tabularFigures,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summariesAsync = ref.watch(monthSummariesProvider);
    final allTxs = ref.watch(allTransactionsProvider).value ?? [];

    return summariesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Failed to load history: $e')),
      data: (summaries) {
        if (summaries.isEmpty) {
          return const Center(
            child: EmptyState(
              key: Key('history_empty_state'),
              icon: Icons.history_outlined,
              title: 'History appears after your first month closes.',
              message:
                  'When a calendar month ends, its complete financial ledger is saved here.',
            ),
          );
        }

        return ListView.builder(
          key: const Key('expenses_history_list'),
          padding: const EdgeInsets.only(bottom: 24.0),
          itemCount: summaries.length,
          itemBuilder: (context, index) {
            return _buildSummaryCard(context, ref, summaries[index], allTxs);
          },
        );
      },
    );
  }
}
