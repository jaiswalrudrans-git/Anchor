import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/theme.dart';
import '../../../../core/utils/credit_math.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../models/expense_transaction.dart';
import '../../../../providers/expenses_providers.dart';
import '../../../../widgets/motion/count_up_text.dart';
import '../add_transaction_sheet.dart';
import '../credit_details_sheet.dart';
import '../credit_settings_sheet.dart';
import '../deck_card_frame.dart';
import 'card_progress_ring.dart';

class CreditCard extends ConsumerWidget {
  final double parallaxDx;

  const CreditCard({
    super.key,
    this.parallaxDx = 0.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isCurrent = ref.watch(isCurrentMonthSelectedProvider);
    final stats = ref.watch(selectedMonthCreditStatsProvider);
    final creditSettings = ref.watch(creditSettingsProvider).value;

    final hasLimit = isCurrent && (creditSettings?.hasLimit ?? false);
    final limit = creditSettings?.creditLimit ?? 0.0;
    final hasDueDay = isCurrent && (creditSettings?.hasDueDay ?? false);

    // Status chip logic
    String? chipLabel;
    Color chipColor = palette.dataCredit;

    if (stats.isPaidAhead) {
      chipLabel = 'Paid ahead';
      chipColor = palette.dataLeft;
    } else if (stats.isAllClear) {
      chipLabel = 'All clear';
      chipColor = palette.dataLeft;
    } else if (hasDueDay && stats.outstanding > 0.005) {
      final days = CreditMath.daysUntilDue(creditSettings!.billDueDay!);
      chipLabel = days == 0 ? 'Due today' : 'Due in $days day${days == 1 ? '' : 's'}';
      chipColor = days <= 3 ? palette.dataCaution : palette.dataCredit;
    }

    // Ring widget
    final Widget ringWidget;
    if (!stats.hasActivity) {
      ringWidget = CardProgressRing(
        progress: 0.0,
        size: 104.0,
        strokeWidth: 12.0,
        trackColor: palette.border,
        progressColor: palette.border,
        centerChild: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '₹0',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            Text(
              'to repay',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
          ],
        ),
      );
    } else if (stats.outstanding <= 0.005) {
      ringWidget = CardProgressRing(
        progress: 1.0,
        size: 104.0,
        strokeWidth: 12.0,
        trackColor: palette.border,
        progressColor: palette.dataLeft,
        centerChild: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check, size: 20, color: palette.dataLeft),
            Text(
              stats.isPaidAhead
                  ? MoneyFormat.formatCompact(-stats.outstanding)
                  : '₹0',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: palette.dataLeft,
              ),
            ),
            Text(
              stats.isPaidAhead ? 'paid ahead' : 'all clear',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: palette.dataLeft,
              ),
            ),
          ],
        ),
      );
    } else {
      ringWidget = TwoSegmentProgressRing(
        spentRatio: stats.repaidRatio,
        isOverBudget: false,
        spentColor: palette.dataLeft, // repaid (green)
        leftColor: palette.dataSpent, // still to repay (rose)
        trackColor: palette.border,
        centerChild: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            CountUpText(
              value: stats.outstanding,
              formatter: (n) => MoneyFormat.formatCompact(n.toDouble()),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            Text(
              'to repay',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    // Utilization calculation
    final utilRatio = hasLimit
        ? CreditMath.utilizationRatio(stats.outstanding, limit)
        : 0.0;
    final utilTone = CreditMath.utilizationTone(stats.outstanding, limit);
    final Color utilColor = switch (utilTone) {
      CreditUtilizationTone.danger => palette.dataSpent,
      CreditUtilizationTone.caution => palette.dataCaution,
      CreditUtilizationTone.accent => palette.dataCredit,
    };

    return DeckCardFrame(
      headerTitle: 'Credit',
      parallaxDx: parallaxDx,
      tintColor: palette.dataCredit,
      onTap: () => showCreditDetailsSheet(context),
      semanticLabel:
          'Credit card. Taken ${AppDateUtils.formatCurrency(stats.creditTaken)}, repaid ${AppDateUtils.formatCurrency(stats.creditRepaid)}, outstanding ${AppDateUtils.formatCurrency(stats.outstanding)}',
      headerTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isCurrent)
            IconButton(
              key: const Key('credit_card_settings_pencil'),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
              style: IconButton.styleFrom(
                minimumSize: const Size(22, 22),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(
                Icons.edit_outlined,
                size: 14,
                color: palette.dataCredit,
              ),
              tooltip: 'Edit credit settings',
              onPressed: () => showCreditSettingsSheet(context),
            ),
          if (chipLabel != null) ...[
            if (isCurrent) const SizedBox(width: 6),
            Container(
              key: const Key('credit_card_status_chip'),
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
              decoration: BoxDecoration(
                color: chipColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(
                  color: chipColor.withValues(alpha: 0.35),
                  width: 1.0,
                ),
              ),
              child: Text(
                chipLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: chipColor,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ],
      ),
      ring: ringWidget,
      details: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 220,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              _LegendLine(
                dotColor: palette.dataCredit,
                label: 'Taken this month',
                value: AppDateUtils.formatCurrency(stats.creditTaken),
                palette: palette,
              ),
              const SizedBox(height: 3),
              _LegendLine(
                dotColor: palette.dataLeft,
                label: 'Repaid',
                value: AppDateUtils.formatCurrency(stats.creditRepaid),
                palette: palette,
              ),
              const SizedBox(height: 3),
              _LegendLine(
                dotColor:
                    stats.isPaidAhead ? palette.dataLeft : palette.dataSpent,
                label: stats.isPaidAhead ? 'Paid ahead' : 'To repay',
                value: AppDateUtils.formatCurrency(
                  stats.isPaidAhead
                      ? -stats.outstanding
                      : (stats.outstanding < 0 ? 0 : stats.outstanding),
                ),
                emphasizeValue: stats.outstanding > 0.005,
                valueColor: stats.outstanding > 0.005
                    ? palette.dataSpent
                    : palette.dataLeft,
                palette: palette,
              ),
              if (stats.carriedIn > 0.005) ...[
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.only(left: 13),
                  child: Text(
                    'incl. ${MoneyFormat.formatCompact(stats.carriedIn)} from earlier months',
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
            ],
          ),
        ),
      ),
      footer: (!isCurrent && !hasLimit)
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasLimit) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '${(utilRatio * 100).round()}% of ${MoneyFormat.formatCompact(limit)} limit',
                          key: const Key('credit_utilization_label'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: utilTone == CreditUtilizationTone.accent
                                ? palette.textSecondary
                                : utilColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      key: const Key('credit_utilization_bar'),
                      value: utilRatio.clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: palette.border,
                      valueColor: AlwaysStoppedAnimation<Color>(utilColor),
                    ),
                  ),
                  if (isCurrent) const SizedBox(height: 6),
                ],
                if (isCurrent)
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 28,
                          child: OutlinedButton(
                            key: const Key('credit_card_taken_button'),
                            onPressed: () => showAddTransactionSheet(
                              context,
                              initialAccount: ExpenseAccount.credit,
                              initialTxType: 'spent',
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              foregroundColor: palette.dataCredit,
                              side: BorderSide(
                                color: palette.dataCredit.withValues(alpha: 0.45),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Credit taken',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 28,
                          child: ElevatedButton(
                            key: const Key('credit_card_pay_bill_button'),
                            onPressed: () => showAddTransactionSheet(
                              context,
                              initialAccount: ExpenseAccount.credit,
                              initialTxType: 'credit_payment',
                            ),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              backgroundColor: palette.dataCredit,
                              foregroundColor: palette.onAccent,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Pay bill',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _LegendLine extends StatelessWidget {
  final Color dotColor;
  final String label;
  final String value;
  final bool emphasizeValue;
  final Color? valueColor;
  final AppPalette palette;

  const _LegendLine({
    required this.dotColor,
    required this.label,
    required this.value,
    this.emphasizeValue = false,
    this.valueColor,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: '$label ',
              style: TextStyle(
                fontSize: 11,
                color: palette.textSecondary,
                fontWeight: emphasizeValue ? FontWeight.w600 : FontWeight.w500,
              ),
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: emphasizeValue ? 12 : 11,
                    color: valueColor ?? palette.textPrimary,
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
    );
  }
}
