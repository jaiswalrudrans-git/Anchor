import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../models/savings_goal.dart';
import '../../../../providers/expenses_providers.dart';
import '../deck_card_frame.dart';
import '../goals_sheet.dart';
import 'card_progress_ring.dart';

class GoalCard extends ConsumerWidget {
  final double parallaxDx;

  const GoalCard({
    super.key,
    this.parallaxDx = 0.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final featuredGoal = ref.watch(featuredGoalProvider);

    if (featuredGoal == null) {
      return _buildEmptyState(context, palette);
    }

    return _buildFeaturedState(context, ref, featuredGoal, palette);
  }

  Widget _buildEmptyState(BuildContext context, AppPalette palette) {
    return DeckCardFrame(
      headerTitle: 'Dream buy',
      parallaxDx: parallaxDx,
      tintColor: palette.dataGoal,
      onTap: () => GoalsSheet.show(context),
      semanticLabel: 'Goal card. No active dream buy. Tap to create a goal.',
      ring: DashedProgressRing(
        size: 104.0,
        strokeWidth: 2.0,
        color: palette.dataGoal,
        centerChild: Icon(
          Icons.add,
          size: 28.0,
          color: palette.dataGoal,
        ),
      ),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Save for something big',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
              letterSpacing: -0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            'Set up a Dream Buy to save money with custom goals.',
            style: TextStyle(
              fontSize: 10,
              color: palette.textSecondary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          ElevatedButton.icon(
            key: const Key('create_goal_button'),
            onPressed: () => GoalsSheet.showNewGoalDialog(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.dataGoal,
              foregroundColor: palette.cardRaised,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 30),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
            icon: const Icon(Icons.star_outline, size: 13),
            label: const Text(
              'Create a goal',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedState(
    BuildContext context,
    WidgetRef ref,
    SavingsGoal goal,
    AppPalette palette,
  ) {
    final progress = goal.progress.clamp(0.0, 1.0);
    final pctString = '${(progress * 100).toInt()}%';
    final target = goal.targetAmount ?? 0.0;
    final saved = goal.savedAmount;

    return DeckCardFrame(
      headerTitle: 'Dream buy',
      parallaxDx: parallaxDx,
      tintColor: palette.dataGoal,
      onTap: () => GoalsSheet.showGoalDetailSheet(context, goal.id),
      semanticLabel:
          'Goal card for ${goal.name}. Saved ${AppDateUtils.formatCurrency(saved)} of ${AppDateUtils.formatCurrency(target)}, $pctString reached',
      headerTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
            decoration: BoxDecoration(
              color: palette.dataGoal.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(
                color: palette.dataGoal.withValues(alpha: 0.35),
                width: 1.0,
              ),
            ),
            child: Text(
              pctString,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: palette.dataGoal,
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => GoalsSheet.show(context),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                'All goals',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
      ring: CardProgressRing(
        progress: progress,
        size: 104.0,
        strokeWidth: 10.0,
        trackColor: palette.border,
        progressColor: palette.dataGoal,
        centerChild: Text(
          goal.iconKey ?? '🎯',
          style: const TextStyle(fontSize: 28.0),
        ),
      ),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Goal name
          Text(
            goal.name,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
              letterSpacing: -0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),

          // Amount progress
          Text(
            '${AppDateUtils.formatCurrency(saved)} of ${AppDateUtils.formatCurrency(target)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),

          // Quick-add chips: +₹100, +₹500, +₹1,000
          Wrap(
            spacing: 5.0,
            runSpacing: 4.0,
            children: [
              _QuickAddChip(
                label: '+₹100',
                amount: 100,
                goal: goal,
                palette: palette,
              ),
              _QuickAddChip(
                label: '+₹500',
                amount: 500,
                goal: goal,
                palette: palette,
              ),
              _QuickAddChip(
                label: '+₹1,000',
                amount: 1000,
                goal: goal,
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAddChip extends StatelessWidget {
  final String label;
  final double amount;
  final SavingsGoal goal;
  final AppPalette palette;

  const _QuickAddChip({
    required this.label,
    required this.amount,
    required this.goal,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        GoalsSheet.showAddMoneySheet(
          context,
          goal,
          initialAmount: amount,
        );
      },
      borderRadius: BorderRadius.circular(8.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 3.0),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(
            color: palette.border,
            width: 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
      ),
    );
  }
}
