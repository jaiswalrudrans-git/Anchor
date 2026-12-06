import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/expense_utils.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../providers/expenses_providers.dart';
import '../deck_card_frame.dart';
import 'card_progress_ring.dart';

class CategoriesCard extends ConsumerWidget {
  final double parallaxDx;

  const CategoriesCard({
    super.key,
    this.parallaxDx = 0.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final breakdown = ref.watch(categorySpendBreakdownProvider);
    final period = ref.watch(categoryPeriodProvider);
    final activeFilter = ref.watch(ledgerCategoryFilterProvider);

    // Selected category breakdown item if any
    final selectedItem = activeFilter != null
        ? breakdown.items.firstWhere(
            (i) => i.category == activeFilter,
            orElse: () => breakdown.items.first,
          )
        : null;

    final Color tintColor = activeFilter != null
        ? palette.categoryColor(activeFilter)
        : palette.catGeneral;

    return DeckCardFrame(
      headerTitle: 'Categories',
      parallaxDx: parallaxDx,
      tintColor: tintColor,
      onTap: activeFilter != null
          ? () {
              ref.read(ledgerCategoryFilterProvider.notifier).clearFilter();
            }
          : null,
      semanticLabel:
          'Categories card. Total ${AppDateUtils.formatCurrency(breakdown.totalSpent)}. Top category ${breakdown.topCategory ?? "none"}',
      headerTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PeriodChip(
            label: 'Month',
            isSelected: period == CategoryPeriod.month,
            onTap: () {
              ref.read(categoryPeriodProvider.notifier).setPeriod(
                  CategoryPeriod.month);
            },
            palette: palette,
          ),
          const SizedBox(width: 4),
          _PeriodChip(
            label: 'Week',
            isSelected: period == CategoryPeriod.week,
            onTap: () {
              ref.read(categoryPeriodProvider.notifier).setPeriod(
                  CategoryPeriod.week);
            },
            palette: palette,
          ),
        ],
      ),
      customBody: LayoutBuilder(
        builder: (context, constraints) {
          final items = breakdown.items;
          final rows = <List<CategoryItemBreakdown>>[];
          for (var i = 0; i < items.length; i += 3) {
            rows.add(items.sublist(i, math.min(i + 3, items.length)));
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int r = 0; r < rows.length; r++) ...[
                if (r > 0) const SizedBox(height: 4.0),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int c = 0; c < 3; c++) ...[
                        if (c > 0) const SizedBox(width: 8.0),
                        if (c < rows[r].length)
                          Expanded(
                            child: _CategoryRingCell(
                              item: rows[r][c],
                              isSelected: activeFilter == rows[r][c].category,
                              isDimmed: activeFilter != null &&
                                  activeFilter != rows[r][c].category,
                              onTap: () {
                                final notifier = ref.read(
                                    ledgerCategoryFilterProvider.notifier);
                                if (activeFilter == rows[r][c].category) {
                                  notifier.clearFilter();
                                } else {
                                  notifier.setFilter(rows[r][c].category);
                                }
                              },
                              palette: palette,
                            ),
                          )
                        else
                          const Expanded(child: SizedBox.shrink()),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (activeFilter != null && selectedItem != null) ...[
            // Selected category summary: Food: ₹486 • 45% • 3 items
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: tintColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${selectedItem.category}: ${AppDateUtils.formatCurrency(selectedItem.amount)} • ${selectedItem.percentage.toStringAsFixed(0)}% • ${selectedItem.itemCount} items (${breakdown.accountFilter.label})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: tintColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () =>
                  ref.read(ledgerCategoryFilterProvider.notifier).clearFilter(),
              child: Text(
                'Clear',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: palette.textMuted,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ] else ...[
            // Default footer: Top: Food 45% (dot in top cat color), scope, & Total ₹1.1k
            if (breakdown.topCategory != null)
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: palette.categoryColor(breakdown.topCategory),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Top: ${breakdown.topCategory} ${breakdown.topCategoryPercentage.toStringAsFixed(0)}%',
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
              )
            else
              Expanded(
                child: Text(
                  'No expenses logged',
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textMuted,
                  ),
                ),
              ),
            const SizedBox(width: 6),
            Container(
              key: const Key('categories_scope_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: breakdown.accountFilter == LedgerAccountFilter.credit
                    ? palette.dataCredit.withValues(alpha: 0.14)
                    : palette.card,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: breakdown.accountFilter == LedgerAccountFilter.credit
                      ? palette.dataCredit.withValues(alpha: 0.35)
                      : palette.border,
                  width: 1.0,
                ),
              ),
              child: Text(
                breakdown.accountFilter.label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: breakdown.accountFilter == LedgerAccountFilter.credit
                      ? palette.dataCredit
                      : palette.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  'Total: ${AppDateUtils.formatCurrency(breakdown.totalSpent)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryRingCell extends StatelessWidget {
  final CategoryItemBreakdown item;
  final bool isSelected;
  final bool isDimmed;
  final VoidCallback onTap;
  final AppPalette palette;

  const _CategoryRingCell({
    required this.item,
    required this.isSelected,
    required this.isDimmed,
    required this.onTap,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final catColor = palette.categoryColor(item.category);
    final hasSpend = item.amount > 0;
    final progress = (item.percentage / 100.0).clamp(0.0, 1.0);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: isDimmed ? 0.40 : 1.0,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 200),
          scale: isSelected ? 1.08 : 1.0,
          child: Tooltip(
            message:
                '${item.category}: ${AppDateUtils.formatCurrency(item.amount)} (${item.percentage.toStringAsFixed(0)}%)',
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2.0,
                    vertical: 1.0,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Ring with category icon
                      SizedBox(
                        width: 44.0,
                        height: 44.0,
                        child: CardProgressRing(
                          progress: hasSpend ? progress : 0.0,
                          size: 44.0,
                          strokeWidth: 4.5,
                          trackColor: palette.border,
                          progressColor: hasSpend ? catColor : palette.border,
                          centerChild: Icon(
                            getExpenseCategoryIcon(item.category, 'spent'),
                            size: 16.0,
                            color: hasSpend ? catColor : palette.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2.0),
                      // Category amount
                      Text(
                        hasSpend
                            ? MoneyFormat.formatCompact(item.amount)
                            : '₹0',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: hasSpend
                              ? palette.textPrimary
                              : palette.textMuted,
                          height: 1.1,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 1.0),
                      // Percentage or label
                      Text(
                        hasSpend
                            ? '${item.percentage.toStringAsFixed(0)}%'
                            : '0%',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: hasSpend ? catColor : palette.textMuted,
                          height: 1.1,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final AppPalette palette;

  const _PeriodChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected ? palette.accent : palette.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? palette.accent : palette.border,
            width: 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: isSelected ? palette.onAccent : palette.textSecondary,
          ),
        ),
      ),
    );
  }
}
