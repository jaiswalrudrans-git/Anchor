import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/dimens.dart';
import '../../../core/constants/motion.dart';
import '../../../core/constants/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/expense_utils.dart';
import '../../../providers/expenses_providers.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/motion/animated_progress_bar.dart';
import '../../../widgets/motion/count_up_text.dart';
import 'edit_allowance_dialog.dart';

/// 4-Metric interactive cash flow header for the active month:
/// 1. Monthly Allowance (editable, tap to filter income in ledger)
/// 2. Spent This Month (tap to filter expenses in ledger)
/// 3. Remaining Balance = (Total Pool) - (Spent + Saved)
/// 4. Savings Locker = Total accumulated savings (tap to filter savings in ledger)
///
/// Features a dynamic spending progress bar calibrated against the total pool
/// (allowance + received income) with safe daily burn rate pace and deficit recovery.
class ExpenseMetricsHeader extends ConsumerWidget {
  const ExpenseMetricsHeader({super.key});

  Future<void> _showCoverDeficitDialog(
    BuildContext context,
    WidgetRef ref,
    double deficit,
    double availableSavings,
  ) async {
    final coverAmount = min(deficit, availableSavings);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cover Deficit from Savings'),
        content: Text(
          'Transfer ${AppDateUtils.formatCurrency(coverAmount)} from your Savings Locker to clear this month\'s deficit?\n\n'
          'This will log an inflow transaction ("Transfer from Savings Locker") in your ledger to balance your accounts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cover Deficit'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ref
            .read(allTransactionsProvider.notifier)
            .coverDeficitFromSavings(deficit);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Transferred ${AppDateUtils.formatCurrency(coverAmount)} from Savings Locker to balance this month.',
              ),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to transfer from savings: $e')),
          );
        }
      }
    }
  }

  Widget _buildMetricCard({
    required BuildContext context,
    required WidgetRef ref,
    required String label,
    required double value,
    required Key key,
    Widget? trailingAction,
    String? subtitle,
    Color? subtitleColor,
    bool isRemainingCard = false,
    bool isPositive = true,
    String? filterType,
  }) {
    final palette = context.palette;
    final activeFilter = ref.watch(ledgerFilterProvider);
    final isSelected = filterType != null && activeFilter == filterType;

    Color? bg;
    Color? border;
    if (isSelected) {
      bg = palette.accentSoft;
      border = palette.accent.withValues(alpha: 0.5);
    } else if (isRemainingCard) {
      bg = isPositive ? palette.accentSoft : palette.dangerSoft;
      border = isPositive
          ? palette.accent.withValues(alpha: 0.35)
          : palette.danger.withValues(alpha: 0.35);
    }

    final card = AppCard(
      backgroundColor: bg,
      borderColor: border,
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? palette.accent : palette.textSecondary,
                    letterSpacing: 0.6,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ?trailingAction,
            ],
          ),
          const SizedBox(height: 6),
          CountUpText(
            value: value,
            duration: const Duration(milliseconds: 300),
            formatter: (v) => AppDateUtils.formatCurrency(v.toDouble()),
            style: TextStyle(
              fontSize: isRemainingCard ? 18 : 16,
              fontWeight: FontWeight.w700,
              color: isRemainingCard
                  ? (isPositive ? palette.textPrimary : palette.danger)
                  : palette.textPrimary,
              letterSpacing: -0.3,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: subtitleColor ?? palette.textSecondary,
                fontFeatures: AppTypography.tabularFigures,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );

    return KeyedSubtree(
      key: key,
      child: filterType != null
          ? InkWell(
              onTap: () =>
                  ref.read(ledgerFilterProvider.notifier).setFilter(filterType),
              borderRadius: AppDimens.borderRadiusMd,
              child: card,
            )
          : card,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isCurrent = ref.watch(isCurrentMonthSelectedProvider);

    final settings = ref.watch(expenseSettingsProvider).value;
    final allowance = settings?.monthlyAllowance ?? 0.0;
    final totalSavings = settings?.totalSavings ?? 0.0;

    final spent = ref.watch(currentMonthSpentProvider);
    final totalPool = ref.watch(currentMonthTotalPoolProvider);
    final remaining = ref.watch(currentMonthRemainingBalanceProvider);

    final dailySafeSpend = ref.watch(currentMonthDailySafeSpendProvider);

    final isOverBudget = remaining < 0;
    final tone = getSpendingTone(spent, totalPool);
    final toneColor = tone == SpendingTone.danger
        ? palette.danger
        : (tone == SpendingTone.warning ? palette.warning : palette.accent);

    final allowanceCard = _buildMetricCard(
      context: context,
      ref: ref,
      label: 'MONTHLY ALLOWANCE',
      value: allowance,
      key: const Key('metric_card_allowance'),
      filterType: 'received',
      trailingAction: IconButton(
        key: const Key('edit_allowance_button'),
        icon: const Icon(Icons.edit_outlined, size: 15),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        splashRadius: 14,
        tooltip: 'Edit monthly allowance',
        onPressed: () => EditAllowanceDialog.show(context, allowance),
      ),
    );

    final spentCard = _buildMetricCard(
      context: context,
      ref: ref,
      label: 'SPENT THIS MONTH',
      value: spent,
      key: const Key('metric_card_spent'),
      filterType: 'spent',
    );

    final remainingCard = _buildMetricCard(
      context: context,
      ref: ref,
      label: 'REMAINING BALANCE',
      value: remaining,
      key: const Key('metric_card_remaining'),
      isRemainingCard: true,
      isPositive: remaining >= 0,
      subtitle: dailySafeSpend > 0
          ? '⚡ ${AppDateUtils.formatCurrency(dailySafeSpend)}/d safe pace'
          : (isOverBudget ? '⚠️ Over budget' : null),
      subtitleColor: isOverBudget ? palette.danger : palette.accent,
    );

    final savingsCard = _buildMetricCard(
      context: context,
      ref: ref,
      label: 'SAVINGS LOCKER',
      value: totalSavings,
      key: const Key('metric_card_savings'),
      filterType: 'saved',
    );

    final progressFraction = totalPool > 0
        ? (spent / totalPool).clamp(0.0, 1.0)
        : 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 4 Metrics Grid: 1 row on medium/expanded (>=600), 2x2 on compact
            if (isWide)
              Row(
                children: [
                  Expanded(child: allowanceCard),
                  const SizedBox(width: 8),
                  Expanded(child: spentCard),
                  const SizedBox(width: 8),
                  Expanded(child: remainingCard),
                  const SizedBox(width: 8),
                  Expanded(child: savingsCard),
                ],
              )
            else
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: allowanceCard),
                      const SizedBox(width: 8),
                      Expanded(child: spentCard),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: remainingCard),
                      const SizedBox(width: 8),
                      Expanded(child: savingsCard),
                    ],
                  ),
                ],
              ),

            // Spending progress bar (Current month only)
            if (isCurrent) ...[
              const SizedBox(height: 12),
              if (allowance <= 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: AppDimens.borderRadiusSm,
                    border: Border.all(
                      color: palette.border,
                      width: AppDimens.hairline,
                    ),
                  ),
                  child: constraints.maxWidth < 450
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: palette.textSecondary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Set your monthly allowance to track your spending.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                key: const Key('set_allowance_nudge_button'),
                                onPressed: () => EditAllowanceDialog.show(
                                  context,
                                  allowance,
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  'Set allowance',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: palette.accent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: palette.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Set your monthly allowance to track your spending.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              key: const Key('set_allowance_nudge_button'),
                              onPressed: () =>
                                  EditAllowanceDialog.show(context, allowance),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Set allowance',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                )
              else ...[
                AnimatedProgressBar(
                  value: progressFraction,
                  height: 6.0,
                  colorOverride: toneColor,
                  duration: Motion.base,
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        getSpendingCaption(spent, totalPool),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isOverBudget
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isOverBudget
                              ? palette.danger
                              : palette.textSecondary,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      totalPool > 0
                          ? '${(spent / totalPool * 100).toStringAsFixed(0)}%'
                          : '0%',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: toneColor,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
                if (isOverBudget && totalSavings > 0) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      icon: const Icon(Icons.savings_outlined, size: 14),
                      label: Text(
                        'Cover from Savings (${AppDateUtils.formatCurrency(min(-remaining, totalSavings))})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: palette.accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _showCoverDeficitDialog(
                        context,
                        ref,
                        -remaining,
                        totalSavings,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ],
        );
      },
    );
  }
}
