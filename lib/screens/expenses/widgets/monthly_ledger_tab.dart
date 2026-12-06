import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/dimens.dart';
import '../../../core/constants/theme.dart';
import '../../../core/utils/credit_math.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/expense_utils.dart';
import '../../../models/expense_transaction.dart';
import '../../../providers/expenses_providers.dart';
import '../../../widgets/empty_state.dart';
import 'add_transaction_sheet.dart';

class MonthlyLedgerTab extends ConsumerWidget {
  const MonthlyLedgerTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isCurrentMonth = ref.watch(isCurrentMonthSelectedProvider);
    final txs = ref.watch(filteredTransactionsForSelectedMonthProvider);
    final activeCatFilter = ref.watch(ledgerCategoryFilterProvider);
    final accountFilter = ref.watch(ledgerAccountFilterProvider);

    final groupedDays = groupTransactionsByDay(txs);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isShortHeight = constraints.maxHeight < 130;
        final headerWidgets = <Widget>[
          // 1. Slim Month Selector row (no surrounding card): ‹  November 2026  [Current]  ›
          _buildMonthSelector(context, ref),
          const SizedBox(height: 4.0),

          // 2. Account Filter Chips: All | Debit | Credit
          _buildAccountFilterChips(ref, palette, accountFilter),
          const SizedBox(height: 6.0),

          // 3. Active Category Filter chip (if set from Categories card)
          if (activeCatFilter != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
              child: Row(
                children: [
                  InputChip(
                    key: const Key('ledger_category_filter_chip'),
                    avatar: Icon(
                      getExpenseCategoryIcon(activeCatFilter),
                      size: 14,
                      color: palette.accent,
                    ),
                    label: Text('$activeCatFilter ×'),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                    ),
                    backgroundColor: palette.accentSoft,
                    onDeleted: () {
                      ref
                          .read(ledgerCategoryFilterProvider.notifier)
                          .setCategory(null);
                    },
                    deleteIconColor: palette.accent,
                    side: BorderSide(
                      color: palette.accent.withValues(alpha: 0.3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ];

        Widget buildEmptyState() {
          return EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No transactions this month',
            message: 'Log your first one to start tracking.',
            action: isCurrentMonth
                ? Padding(
                    padding: const EdgeInsets.only(top: 12.0),
                    child: ElevatedButton.icon(
                      key: const Key('ledger_empty_add_button'),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Log Transaction'),
                      onPressed: () => AddTransactionSheet.show(context),
                    ),
                  )
                : null,
          );
        }

        if (isShortHeight) {
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ...headerWidgets,
                if (txs.isEmpty)
                  buildEmptyState()
                else
                  for (final dayGroup in groupedDays) ...[
                    _buildDayHeader(dayGroup, palette),
                    for (final tx in dayGroup.transactions)
                      _LedgerTransactionTile(
                        key: ValueKey(tx.id),
                        tx: tx,
                        isCurrentMonth: isCurrentMonth,
                      ),
                  ],
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...headerWidgets,

            // 4. Transactions Ledger or Empty State
            Expanded(
              child: txs.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        child: buildEmptyState(),
                      ),
                    )
                  : ListView.builder(
                      key: const Key('monthly_ledger_list'),
                      padding: const EdgeInsets.only(bottom: 84.0),
                      itemCount: groupedDays.length,
                      itemBuilder: (context, dayIndex) {
                        final dayGroup = groupedDays[dayIndex];
                        return Column(
                          key: ValueKey('day_group_${dayGroup.label}'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildDayHeader(dayGroup, palette),

                            // Day's transaction rows (56 dp tall)
                            for (final tx in dayGroup.transactions)
                              _LedgerTransactionTile(
                                key: ValueKey(tx.id),
                                tx: tx,
                                isCurrentMonth: isCurrentMonth,
                              ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDayHeader(
    DayGroupedTransactions dayGroup,
    AppPalette palette,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 4.0,
        vertical: 8.0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            dayGroup.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.textSecondary,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: formatDayNetSpend(dayGroup.netSpend),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: dayGroup.netSpend > 0
                          ? palette.success
                          : palette.textSecondary,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                  if (dayGroup.creditTaken > 0)
                    TextSpan(
                      text:
                          ' · ${AppDateUtils.formatCurrency(dayGroup.creditTaken)} on credit',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.dataCredit,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountFilterChips(
    WidgetRef ref,
    AppPalette palette,
    LedgerAccountFilter active,
  ) {
    return Row(
      key: const Key('ledger_account_filter_row'),
      children: [
        for (int i = 0; i < LedgerAccountFilter.values.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          _buildAccountChip(
            filter: LedgerAccountFilter.values[i],
            isSelected: active == LedgerAccountFilter.values[i],
            onTap: () => ref
                .read(ledgerAccountFilterProvider.notifier)
                .setFilter(LedgerAccountFilter.values[i]),
            palette: palette,
          ),
        ],
      ],
    );
  }

  Widget _buildAccountChip({
    required LedgerAccountFilter filter,
    required bool isSelected,
    required VoidCallback onTap,
    required AppPalette palette,
  }) {
    final activeColor = filter == LedgerAccountFilter.credit
        ? palette.dataCredit
        : palette.accent;
    final activeBg = filter == LedgerAccountFilter.credit
        ? palette.dataCredit.withValues(alpha: 0.14)
        : palette.accentSoft;

    return InkWell(
      key: Key('ledger_account_filter_${filter.name}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : palette.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? activeColor : palette.border,
            width: 1.0,
          ),
        ),
        child: Text(
          filter.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? activeColor : palette.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildMonthSelector(BuildContext context, WidgetRef ref) {
    final selectedMonth = ref.watch(selectedMonthKeyProvider);
    final availableMonths = ref.watch(availableMonthKeysProvider);
    final isCurrent = ref.watch(isCurrentMonthSelectedProvider);

    final currentIndex = availableMonths.indexOf(selectedMonth);
    final canGoPrev = currentIndex > 0;
    final canGoNext =
        currentIndex >= 0 && currentIndex < availableMonths.length - 1;

    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            key: const Key('prev_month_button'),
            icon: const Icon(Icons.chevron_left, size: 20),
            splashRadius: 18,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: canGoPrev
                ? () => ref
                    .read(selectedMonthKeyProvider.notifier)
                    .selectPrevious(availableMonths)
                : null,
            tooltip: 'Previous month',
          ),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    AppDateUtils.formatMonthTitle(selectedMonth),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isCurrent) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.3),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      'Current',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            key: const Key('next_month_button'),
            icon: const Icon(Icons.chevron_right, size: 20),
            splashRadius: 18,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: canGoNext
                ? () => ref
                    .read(selectedMonthKeyProvider.notifier)
                    .selectNext(availableMonths)
                : null,
            tooltip: 'Next month',
          ),
        ],
      ),
    );
  }
}

class _LedgerTransactionTile extends ConsumerStatefulWidget {
  final ExpenseTransaction tx;
  final bool isCurrentMonth;

  const _LedgerTransactionTile({
    super.key,
    required this.tx,
    required this.isCurrentMonth,
  });

  @override
  ConsumerState<_LedgerTransactionTile> createState() =>
      _LedgerTransactionTileState();
}

class _LedgerTransactionTileState extends ConsumerState<_LedgerTransactionTile> {
  bool _isHovered = false;

  Future<bool> _confirmDeletionIfNeeded(BuildContext context) async {
    final tx = widget.tx;

    if (tx.goalId != null) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete Goal Transaction'),
          content: Text(
            'Delete "${tx.title}" (${AppDateUtils.formatCurrency(tx.amount)})?\n\nThis will adjust your goal\'s saved balance.',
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
      return confirm == true;
    }

    if (tx.isCreditPurchase) {
      final allTxs = ref.read(allTransactionsProvider).value ?? [];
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
        return confirm == true;
      }
    }

    return true;
  }

  Future<void> _handleDelete(
    BuildContext context, {
    bool skipConfirm = false,
  }) async {
    final tx = widget.tx;
    if (!skipConfirm) {
      final ok = await _confirmDeletionIfNeeded(context);
      if (!ok || !context.mounted) return;
    }

    final allTxsNotifier = ref.read(allTransactionsProvider.notifier);
    try {
      await allTxsNotifier.deleteTransaction(tx);
      if (context.mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: const Text('Transaction deleted.'),
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                allTxsNotifier.restoreTransaction(tx);
              },
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tx = widget.tx;
    final isCurrent = widget.isCurrentMonth;

    final isCreditPurchase = tx.isCreditPurchase;
    final isCreditPayment = tx.isCreditPayment;
    final isSpent = tx.txType == 'spent';
    final isReceived = tx.txType == 'received';
    final isGoalIn = tx.txType == 'goal_in';
    final isGoalOut = tx.txType == 'goal_out';
    final isGoalBought = tx.txType == 'goal_bought';

    // Amount styling & formatting
    final String amountText;
    final Color amountColor;
    if (isCreditPurchase) {
      amountText = AppDateUtils.formatCurrency(tx.amount);
      amountColor = palette.textPrimary;
    } else if (isCreditPayment) {
      amountText = '-${AppDateUtils.formatCurrency(tx.amount)}';
      amountColor = palette.textPrimary;
    } else if (isSpent) {
      amountText = '-${AppDateUtils.formatCurrency(tx.amount)}';
      amountColor = palette.textPrimary;
    } else if (isReceived || isGoalOut) {
      amountText = '+${AppDateUtils.formatCurrency(tx.amount)}';
      amountColor = palette.success;
    } else if (isGoalIn) {
      amountText = AppDateUtils.formatCurrency(tx.amount);
      amountColor = palette.accent;
    } else {
      // goal_bought
      amountText = AppDateUtils.formatCurrency(tx.amount);
      amountColor = palette.textPrimary;
    }

    // Icon logic & category tile colors
    final IconData iconData;
    final Color tileIconColor;
    final Color tileBgColor;

    if (isCreditPayment) {
      iconData = Icons.credit_score_outlined;
      tileIconColor = palette.success;
      tileBgColor = palette.successSoft;
    } else if (isGoalIn || isGoalOut) {
      iconData = Icons.track_changes;
      tileIconColor = palette.dataGoal;
      tileBgColor = palette.dataGoal.withValues(alpha: 0.16);
    } else if (isGoalBought) {
      iconData = Icons.check_circle_outline;
      tileIconColor = palette.dataGoal;
      tileBgColor = palette.dataGoal.withValues(alpha: 0.16);
    } else {
      iconData = getExpenseCategoryIcon(tx.category, tx.txType);
      tileIconColor = palette.categoryColor(tx.category);
      tileBgColor = tileIconColor.withValues(alpha: 0.16);
    }

    final displayTitle = isCreditPayment && tx.title.trim().isEmpty
        ? 'Credit paid'
        : tx.title;

    final isDesktopPlatform = defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;

    final rowContent = MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Container(
        height: 56.0,
        margin: const EdgeInsets.only(bottom: 6.0),
        padding: const EdgeInsets.symmetric(horizontal: 12.0),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(14.0),
          border: Border.all(color: palette.border, width: AppDimens.hairline),
        ),
        child: Row(
          children: [
            // Category / account icon tile
            Container(
              width: 36.0,
              height: 36.0,
              decoration: BoxDecoration(
                color: tileBgColor,
                borderRadius: BorderRadius.circular(10.0),
              ),
              alignment: Alignment.center,
              child: Icon(iconData, size: 18.0, color: tileIconColor),
            ),
            const SizedBox(width: 12.0),

            // Title & Caption (no clock time)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          displayTitle,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isCreditPayment) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.successSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Bill',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: palette.success,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2.0),
                  if (tx.isCredit || isCreditPayment)
                    Row(
                      children: [
                        Icon(
                          Icons.credit_card,
                          size: 16,
                          color: palette.dataCredit,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            isCreditPayment
                                ? 'Credit'
                                : '${tx.category} · Credit',
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      tx.category,
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8.0),

            // Hover delete button on desktop
            if (isCurrent && isDesktopPlatform && _isHovered) ...[
              IconButton(
                key: Key('delete_transaction_${tx.id}'),
                icon: Icon(Icons.delete_outline, size: 18, color: palette.danger),
                tooltip: 'Delete transaction',
                splashRadius: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _handleDelete(context),
              ),
              const SizedBox(width: 4.0),
            ],

            // Amount right-aligned
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amountText,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: amountColor,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
                if (isCreditPurchase)
                  Text(
                    'on credit',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: palette.dataCredit,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    // If past month: strictly read-only (no swipe delete)
    if (!isCurrent) {
      return rowContent;
    }

    // Touch swipe left delete with red-soft background & trash icon
    return Dismissible(
      key: ValueKey('tx_dismiss_${tx.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        height: 56.0,
        margin: const EdgeInsets.only(bottom: 6.0),
        padding: const EdgeInsets.only(right: 20.0),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: palette.dangerSoft,
          borderRadius: BorderRadius.circular(14.0),
        ),
        child: Icon(Icons.delete_outline, color: palette.danger, size: 22),
      ),
      confirmDismiss: (_) => _confirmDeletionIfNeeded(context),
      onDismissed: (_) => _handleDelete(context, skipConfirm: true),
      child: rowContent,
    );
  }
}
