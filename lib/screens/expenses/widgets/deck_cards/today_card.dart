import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../providers/expenses_providers.dart';
import '../../../../widgets/motion/count_up_text.dart';
import '../add_transaction_sheet.dart';
import '../deck_card_frame.dart';
import '../today_details_sheet.dart';
import 'card_progress_ring.dart';

class TodayCard extends ConsumerWidget {
  final VoidCallback? onLogExpense;
  final double parallaxDx;

  const TodayCard({
    super.key,
    this.onLogExpense,
    this.parallaxDx = 0.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final limitInfo = ref.watch(todayLimitInfoProvider);
    final todayTxs = ref.watch(todayTransactionsProvider);
    final todayCreditTxs = ref.watch(todayCreditPurchasesProvider);

    final spent = limitInfo.spentToday;
    final limit = limitInfo.dailyLimit;
    final remaining = limitInfo.remainingToday;
    final isOverLimit = limitInfo.isOverLimit;
    final overAmount = isOverLimit ? (spent - limit) : 0.0;
    final spentRatio = limit > 0 ? (spent / limit) : 0.0;
    final leftFrac = limit > 0 ? ((limit - spent) / limit) : 1.0;

    // Tint and status tokens
    final Color tintColor;
    final Color leftColor;
    final String statusLabel;

    if (isOverLimit) {
      statusLabel = 'Over limit';
      tintColor = palette.dataSpent;
      leftColor = palette.dataSpent;
    } else if (spentRatio >= 0.75 || leftFrac < 0.25) {
      statusLabel = 'Careful';
      tintColor = palette.dataCaution;
      leftColor = palette.dataCaution;
    } else {
      statusLabel = 'On track';
      tintColor = palette.dataLeft;
      leftColor = palette.dataLeft;
    }

    return DeckCardFrame(
      headerTitle: 'Today',
      headerSubtitle: 'Debit',
      parallaxDx: parallaxDx,
      tintColor: tintColor,
      onTap: () => showTodayDetailsSheet(context),
      semanticLabel:
          'Today card. Spent ${AppDateUtils.formatCurrency(spent)} of ${AppDateUtils.formatCurrency(limit)} safe limit, $statusLabel',
      headerTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
            decoration: BoxDecoration(
              color: tintColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(
                color: tintColor.withValues(alpha: 0.35),
                width: 1.0,
              ),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: tintColor,
                letterSpacing: -0.2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: const Key('today_quick_add_button'),
            icon: const Icon(Icons.add, size: 16),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            tooltip: 'Log expense for today',
            style: IconButton.styleFrom(
              backgroundColor: palette.card,
              foregroundColor: palette.textPrimary,
              side: BorderSide(color: palette.border, width: 1.0),
            ),
            onPressed: () {
              if (onLogExpense != null) {
                onLogExpense!();
              } else {
                showAddTransactionSheet(context, initialDate: DateTime.now());
              }
            },
          ),
        ],
      ),
      ring: TwoSegmentProgressRing(
        spentRatio: spentRatio,
        isOverBudget: isOverLimit,
        spentColor: palette.dataSpent,
        leftColor: leftColor,
        trackColor: palette.border,
        centerChild: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isOverLimit) ...[
              CountUpText(
                value: overAmount,
                formatter: (n) => '-₹${AppDateUtils.formatCurrency(n.toDouble()).replaceAll('₹', '')}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: palette.dataSpent,
                ),
              ),
              Text(
                'over',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: palette.dataSpent,
                ),
              ),
            ] else ...[
              CountUpText(
                value: remaining,
                formatter: (n) => '₹${AppDateUtils.formatCurrency(n.toDouble()).replaceAll('₹', '')}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              Text(
                'left',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Dotted legend: Spent today
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: palette.dataSpent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: 'Spent ',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    children: [
                      TextSpan(
                        text: AppDateUtils.formatCurrency(spent),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),

          // Dotted legend: Daily limit
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: leftColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: 'Safe limit ',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    children: [
                      TextSpan(
                        text: AppDateUtils.formatCurrency(limit),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Today's items status preview + optional credit purchase chips
          if (todayCreditTxs.isEmpty)
            Text(
              todayTxs.isEmpty
                  ? 'No items logged today'
                  : '${todayTxs.length} item${todayTxs.length == 1 ? "" : "s"} logged today',
              style: TextStyle(
                fontSize: 11,
                color: palette.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (todayTxs.isNotEmpty) ...[
                    Text(
                      '${todayTxs.length} debit',
                      style: TextStyle(
                        fontSize: 10,
                        color: palette.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  for (int i = 0; i < todayCreditTxs.length && i < 2; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Tooltip(
                      message: 'On credit, not counted in your debit balance',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.dataCredit.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: palette.dataCredit.withValues(alpha: 0.35),
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.credit_card,
                              size: 11,
                              color: palette.dataCredit,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              MoneyFormat.formatCompact(todayCreditTxs[i].amount),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: palette.dataCredit,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (todayCreditTxs.length > 2) ...[
                    const SizedBox(width: 4),
                    Text(
                      '+${todayCreditTxs.length - 2}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: palette.dataCredit,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
