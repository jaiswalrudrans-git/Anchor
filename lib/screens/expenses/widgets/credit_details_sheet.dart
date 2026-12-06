import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/theme.dart';
import '../../../core/utils/credit_math.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/expense_utils.dart';
import '../../../models/expense_transaction.dart';
import '../../../providers/expenses_providers.dart';
import 'credit_settings_sheet.dart';

Future<void> showCreditDetailsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const CreditDetailsSheet(),
  );
}

class CreditDetailsSheet extends ConsumerWidget {
  const CreditDetailsSheet({super.key});

  Future<void> _deleteCreditTx(
    BuildContext context,
    WidgetRef ref,
    ExpenseTransaction tx,
    List<ExpenseTransaction> allTxs,
  ) async {
    if (tx.isCreditPurchase) {
      final paidAhead = CreditMath.paidAheadIfDeleted(allTxs, tx);
      if (paidAhead != null) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Credit Purchase'),
            content: Text(
              'You will be marked as paid ahead by ${AppDateUtils.formatCurrency(paidAhead)}.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (confirm != true) return;
      }
    }

    final notifier = ref.read(allTransactionsProvider.notifier);
    await notifier.deleteTransaction(tx);
    if (context.mounted) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Transaction deleted.'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => notifier.restoreTransaction(tx),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isCurrent = ref.watch(isCurrentMonthSelectedProvider);
    final monthKey = ref.watch(selectedMonthKeyProvider);
    final monthDisplay = AppDateUtils.formatMonthTitle(monthKey);
    final allTxs = ref.watch(allTransactionsProvider).value ?? [];
    final stats = ref.watch(selectedMonthCreditStatsProvider);
    final creditSettings = ref.watch(creditSettingsProvider).value;

    final monthCreditTxs = ref
        .watch(transactionsForSelectedMonthProvider)
        .where((t) => t.isCreditPurchase || t.isCreditPayment)
        .toList()
      ..sort((a, b) => b.txDate.compareTo(a.txDate));

    // Last 6 months timeline ending at selected monthKey
    final last6Months = <CreditMonthStats>[];
    String cursor = monthKey;
    for (int i = 0; i < 6; i++) {
      last6Months.add(CreditMath.computeMonthStats(allTxs, cursor));
      cursor = AppDateUtils.prevMonthKey(cursor);
    }

    final hasLimit = creditSettings?.hasLimit ?? false;
    final limit = creditSettings?.creditLimit ?? 0.0;
    final utilRatio = hasLimit
        ? CreditMath.utilizationRatio(stats.outstanding, limit)
        : 0.0;

    final String dueDateText;
    if (creditSettings?.hasDueDay == true && stats.outstanding > 0.005) {
      final due = CreditMath.nextDueDate(creditSettings!.billDueDay!);
      final days = CreditMath.daysUntilDue(creditSettings.billDueDay!);
      final formattedDate = DateFormat('d MMM').format(due);
      dueDateText = days == 0
          ? 'Due today ($formattedDate)'
          : 'Due $formattedDate ($days day${days == 1 ? '' : 's'})';
    } else if (creditSettings?.hasDueDay == true) {
      dueDateText = 'Bill due day: ${creditSettings!.billDueDay}';
    } else {
      dueDateText = 'Not set';
    }

    final isDesktopPlatform = defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;

    return Container(
      key: const Key('credit_details_sheet'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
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
        child: SingleChildScrollView(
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Credit details',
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
                  ),
                  TextButton.icon(
                    key: const Key('edit_credit_settings_button'),
                    onPressed: () => showCreditSettingsSheet(context),
                    icon: const Icon(Icons.tune_outlined, size: 15),
                    label: const Text(
                      'Edit credit settings',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),

              const SizedBox(height: 12),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 14),

              // Metrics Grid
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Carried in',
                      value: AppDateUtils.formatCurrency(stats.carriedIn),
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Taken this month',
                      value: AppDateUtils.formatCurrency(stats.creditTaken),
                      color: palette.dataCredit,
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
                      label: 'Repaid',
                      value: AppDateUtils.formatCurrency(stats.creditRepaid),
                      color: palette.dataLeft,
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricTile(
                      label: stats.isPaidAhead ? 'Paid ahead' : 'To repay',
                      value: AppDateUtils.formatCurrency(
                        stats.isPaidAhead
                            ? -stats.outstanding
                            : (stats.outstanding < 0 ? 0 : stats.outstanding),
                      ),
                      color: stats.outstanding > 0.005
                          ? palette.dataSpent
                          : palette.dataLeft,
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
                      label: 'Utilization',
                      value: hasLimit
                          ? '${(utilRatio * 100).round()}% of ${AppDateUtils.formatCurrency(limit)}'
                          : 'No limit set',
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Due date',
                      value: dueDateText,
                      palette: palette,
                    ),
                  ),
                ],
              ),

              // Last 6 months breakdown
              const SizedBox(height: 18),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 12),
              Text(
                'LAST 6 MONTHS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              for (final m in last6Months)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppDateUtils.formatMonthTitle(m.monthKey),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          '${AppDateUtils.formatCurrency(m.creditTaken)} / ${AppDateUtils.formatCurrency(m.creditRepaid)} / ${AppDateUtils.formatCurrency(m.outstanding < 0 ? 0 : m.outstanding)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textSecondary,
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),

              // Month's credit transactions
              const SizedBox(height: 18),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 12),
              Text(
                'CREDIT ACTIVITY (${monthCreditTxs.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              if (monthCreditTxs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                  child: Text(
                    'No credit purchases or payments this month.',
                    style: TextStyle(fontSize: 12, color: palette.textMuted),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final tx in monthCreditTxs) ...[
                  _buildTxRow(
                    context: context,
                    ref: ref,
                    tx: tx,
                    allTxs: allTxs,
                    isCurrent: isCurrent,
                    isDesktopPlatform: isDesktopPlatform,
                    palette: palette,
                  ),
                  const SizedBox(height: 6),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTxRow({
    required BuildContext context,
    required WidgetRef ref,
    required ExpenseTransaction tx,
    required List<ExpenseTransaction> allTxs,
    required bool isCurrent,
    required bool isDesktopPlatform,
    required AppPalette palette,
  }) {
    final isPayment = tx.isCreditPayment;
    final catColor =
        isPayment ? palette.success : palette.categoryColor(tx.category);
    final tile = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border, width: 1.0),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: catColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              getExpenseCategoryIcon(tx.category, tx.txType),
              size: 16,
              color: catColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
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
                  isPayment
                      ? 'Credit payment • ${AppDateUtils.formatDate(tx.txDate)}'
                      : '${tx.category} • ${AppDateUtils.formatDate(tx.txDate)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            isPayment
                ? '-${AppDateUtils.formatCurrency(tx.amount)}'
                : AppDateUtils.formatCurrency(tx.amount),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isPayment ? palette.dataLeft : palette.textPrimary,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          if (isCurrent && isDesktopPlatform)
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 16),
              color: palette.textMuted,
              tooltip: 'Delete',
              onPressed: () => _deleteCreditTx(context, ref, tx, allTxs),
            ),
        ],
      ),
    );

    if (!isCurrent) return tile;

    return Dismissible(
      key: ValueKey('credit_detail_tx_${tx.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        decoration: BoxDecoration(
          color: palette.danger,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: Icon(Icons.delete, color: palette.onDanger, size: 20),
      ),
      confirmDismiss: (_) async {
        if (tx.isCreditPurchase) {
          final paidAhead = CreditMath.paidAheadIfDeleted(allTxs, tx);
          if (paidAhead != null) {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Delete Credit Purchase'),
                content: Text(
                  'You will be marked as paid ahead by ${AppDateUtils.formatCurrency(paidAhead)}.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            );
            return ok == true;
          }
        }
        return true;
      },
      onDismissed: (_) =>
          ref.read(allTransactionsProvider.notifier).deleteTransaction(tx),
      child: tile,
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
              fontSize: 13,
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
