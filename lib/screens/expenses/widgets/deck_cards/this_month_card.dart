import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../providers/expenses_providers.dart';
import '../../../../widgets/motion/count_up_text.dart';
import '../deck_card_frame.dart';
import '../edit_allowance_dialog.dart';
import '../month_details_sheet.dart';
import 'card_progress_ring.dart';

class ThisMonthCard extends ConsumerWidget {
  final VoidCallback? onSetAllowance;
  final double parallaxDx;

  const ThisMonthCard({
    super.key,
    this.onSetAllowance,
    this.parallaxDx = 0.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isCurrent = ref.watch(isCurrentMonthSelectedProvider);

    final double allowance;
    final double spent;
    final double remaining;
    final double safePace;
    final double creditRepaid;

    if (isCurrent) {
      final settings = ref.watch(expenseSettingsProvider).value;
      allowance = settings?.monthlyAllowance ?? 0.0;
      spent = ref.watch(currentMonthSpentProvider);
      remaining = ref.watch(currentMonthRemainingBalanceProvider);
      safePace = ref.watch(currentMonthDailySafeSpendProvider);
      creditRepaid = ref.watch(currentMonthCreditRepaidProvider);
    } else {
      final summary = ref.watch(summaryForSelectedMonthProvider);
      allowance = summary?.allowance ?? 0.0;
      spent = summary?.spent ?? 0.0;
      remaining = summary != null ? summary.remainder : 0.0;
      safePace = 0.0;
      creditRepaid = summary?.creditRepaid ?? 0.0;
    }

    final hasAllowance = allowance > 0;
    final isOverBudget = hasAllowance && spent > allowance;
    final spentRatio = hasAllowance ? (spent / allowance) : 0.0;
    final overAmount = isOverBudget ? (spent - allowance) : 0.0;
    final leftFrac = hasAllowance ? ((allowance - spent) / allowance) : 1.0;

    // Tint and status tokens
    final Color tintColor;
    final String statusLabel;
    final Color leftColor;

    if (!hasAllowance) {
      statusLabel = 'Budget unset';
      tintColor = palette.catGeneral;
      leftColor = palette.dataLeft;
    } else if (isOverBudget) {
      statusLabel = 'Over budget';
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
      headerTitle: 'This month',
      headerSubtitle: 'Debit',
      parallaxDx: parallaxDx,
      tintColor: tintColor,
      onTap: () => showMonthDetailsSheet(context),
      semanticLabel:
          'This month card. Spent ${AppDateUtils.formatCurrency(spent)}, $statusLabel',
      headerTrailing: Container(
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
      ring: TwoSegmentProgressRing(
        spentRatio: spentRatio,
        isOverBudget: isOverBudget,
        spentColor: palette.dataSpent,
        leftColor: leftColor,
        trackColor: palette.border,
        centerChild: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isOverBudget) ...[
              CountUpText(
                value: overAmount,
                formatter: (n) => '-₹${MoneyFormat.formatCompact(n.toDouble())}',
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
                value: hasAllowance ? remaining : spent,
                formatter: (n) => '₹${MoneyFormat.formatCompact(n.toDouble())}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              Text(
                hasAllowance ? 'left' : 'spent',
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
          // Dotted legend: Spent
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
              Text(
                'Spent',
                style: TextStyle(
                  fontSize: 12,
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  AppDateUtils.formatCurrency(spent),
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (creditRepaid > 0.005) ...[
            const SizedBox(height: 1),
            Padding(
              padding: const EdgeInsets.only(left: 13),
              child: Text(
                'incl. ${MoneyFormat.formatCompact(creditRepaid)} credit bill',
                style: TextStyle(
                  fontSize: 10,
                  color: palette.textMuted,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          const SizedBox(height: 5),

          // Dotted legend: Left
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
                    text: isOverBudget ? 'Over ' : 'Left ',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    children: [
                      TextSpan(
                        text: AppDateUtils.formatCurrency(
                          isOverBudget ? overAmount : remaining,
                        ),
                        style: TextStyle(
                          color: isOverBudget ? palette.dataSpent : palette.textPrimary,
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

          // Safe pace line with bolt icon
          if (isCurrent && hasAllowance)
            Row(
              children: [
                Icon(Icons.bolt, size: 13, color: palette.dataLeft),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${AppDateUtils.formatCurrency(safePace)}/day safe pace',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),

          const SizedBox(height: 4),

          // Allowance line with pencil edit button
          Row(
            children: [
              Flexible(
                flex: 0,
                child: Text(
                  'Allowance',
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    hasAllowance
                        ? AppDateUtils.formatCurrency(allowance)
                        : 'Not set',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: palette.textMuted,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
              if (isCurrent)
                IconButton(
                  key: const Key('edit_allowance_button'),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                  style: IconButton.styleFrom(
                    minimumSize: const Size(20, 20),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 13,
                    color: palette.accent,
                  ),
                  tooltip: 'Edit allowance',
                  onPressed: () {
                    EditAllowanceDialog.show(context, allowance);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
