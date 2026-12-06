import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/haptics.dart';
import '../../../models/savings_goal.dart';
import '../../../providers/expenses_providers.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/motion/animated_progress_bar.dart';
import '../../../widgets/responsive/adaptive_sheet.dart';
import 'deck_cards/card_progress_ring.dart';

IconData getGoalIconData(String? iconKey) {
  switch (iconKey) {
    case 'laptop':
      return Icons.laptop_mac_outlined;
    case 'phone':
      return Icons.phone_iphone_outlined;
    case 'headphones':
      return Icons.headphones_outlined;
    case 'bike':
      return Icons.pedal_bike_outlined;
    case 'flight':
      return Icons.flight_outlined;
    case 'shoes':
      return Icons.shopping_bag_outlined;
    case 'camera':
      return Icons.photo_camera_outlined;
    case 'gamepad':
      return Icons.sports_esports_outlined;
    case 'book':
      return Icons.menu_book_outlined;
    case 'gift':
      return Icons.card_giftcard_outlined;
    case 'home':
      return Icons.home_outlined;
    case 'car':
      return Icons.directions_car_outlined;
    case 'watch':
      return Icons.watch_outlined;
    case 'shirt':
      return Icons.checkroom_outlined;
    case 'gym':
      return Icons.fitness_center_outlined;
    case 'star':
      return Icons.star_outline;
    case 'savings':
    default:
      return Icons.savings_outlined;
  }
}

const List<MapEntry<String, IconData>> kGoalIconOptions = [
  MapEntry('laptop', Icons.laptop_mac_outlined),
  MapEntry('phone', Icons.phone_iphone_outlined),
  MapEntry('headphones', Icons.headphones_outlined),
  MapEntry('bike', Icons.pedal_bike_outlined),
  MapEntry('flight', Icons.flight_outlined),
  MapEntry('shoes', Icons.shopping_bag_outlined),
  MapEntry('camera', Icons.photo_camera_outlined),
  MapEntry('gamepad', Icons.sports_esports_outlined),
  MapEntry('book', Icons.menu_book_outlined),
  MapEntry('gift', Icons.card_giftcard_outlined),
  MapEntry('home', Icons.home_outlined),
  MapEntry('car', Icons.directions_car_outlined),
  MapEntry('watch', Icons.watch_outlined),
  MapEntry('shirt', Icons.checkroom_outlined),
  MapEntry('gym', Icons.fitness_center_outlined),
  MapEntry('star', Icons.star_outline),
];

class GoalsSheet extends ConsumerStatefulWidget {
  const GoalsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showAdaptiveSheet(
      context: context,
      builder: (ctx) => const GoalsSheet(),
    );
  }

  static Future<void> showNewGoalDialog(BuildContext context) {
    return showDialog(
      context: context,
      builder: (ctx) => const _GoalFormDialog(),
    );
  }

  static Future<void> showEditGoalDialog(BuildContext context, SavingsGoal goal) {
    return showDialog(
      context: context,
      builder: (ctx) => _GoalFormDialog(existingGoal: goal),
    );
  }

  static Future<void> showAddMoneySheet(
    BuildContext context,
    SavingsGoal goal, {
    double? initialAmount,
  }) {
    return showAdaptiveSheet(
      context: context,
      builder: (ctx) => _AddMoneyToGoalSheet(
        goal: goal,
        initialAmount: initialAmount,
      ),
    );
  }

  static Future<void> showGoalDetailSheet(BuildContext context, String goalId) {
    return _GoalDetailSheet.show(context, goalId);
  }

  @override
  ConsumerState<GoalsSheet> createState() => _GoalsSheetState();
}

class _GoalsSheetState extends ConsumerState<GoalsSheet> {
  bool _achievedExpanded = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final activeGoals = ref.watch(activeGoalsProvider);
    final achievedGoals = ref.watch(achievedGoalsProvider);
    final generalGoal = ref.watch(generalSavingsGoalProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 10.0),
                  width: 40.0,
                  height: 4.0,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2.0),
                  ),
                ),
              ),

              // Header Row: Goals + New Goal button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Goals',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                        letterSpacing: -0.4,
                      ),
                    ),
                    ElevatedButton.icon(
                      key: const Key('new_goal_button'),
                      onPressed: () => GoalsSheet.showNewGoalDialog(context),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('New goal'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: palette.onAccent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14.0,
                          vertical: 8.0,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Goals List Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                  children: [
                    if (activeGoals.isEmpty && achievedGoals.isEmpty) ...[
                      const SizedBox(height: 32),
                      EmptyState(
                        icon: Icons.savings_outlined,
                        title: 'No goals yet',
                        message: 'Pick something you want and start saving for it.',
                        action: TextButton.icon(
                          onPressed: () => GoalsSheet.showNewGoalDialog(context),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Create a goal'),
                        ),
                      ),
                      const SizedBox(height: 32),
                    ] else ...[
                      // Active Goals Cards
                      for (final goal in activeGoals)
                        _buildGoalCard(context, goal, palette),
                    ],

                    // General Savings Row
                    if (generalGoal != null) ...[
                      const SizedBox(height: 12.0),
                      _buildGeneralSavingsRow(context, generalGoal, palette),
                    ],

                    // Achieved Section
                    if (achievedGoals.isNotEmpty) ...[
                      const SizedBox(height: 20.0),
                      InkWell(
                        onTap: () => setState(() => _achievedExpanded = !_achievedExpanded),
                        borderRadius: BorderRadius.circular(10.0),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Achieved (${achievedGoals.length})',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                              Icon(
                                _achievedExpanded ? Icons.expand_less : Icons.expand_more,
                                color: palette.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_achievedExpanded)
                        for (final goal in achievedGoals)
                          _buildAchievedGoalCard(context, goal, palette),
                    ],

                    const SizedBox(height: 32.0),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGoalCard(BuildContext context, SavingsGoal goal, AppPalette palette) {
    final progress = goal.progress;
    final target = goal.targetAmount ?? 0.0;
    final iconData = getGoalIconData(goal.iconKey);

    return Container(
      key: ValueKey('goal_card_${goal.id}'),
      margin: const EdgeInsets.only(bottom: 12.0),
      child: AppCard(
        onTap: () {
          _GoalDetailSheet.show(context, goal.id);
        },
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                // Square Icon
                Container(
                  width: 44.0,
                  height: 44.0,
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  alignment: Alignment.center,
                  child: Icon(iconData, size: 22, color: palette.accent),
                ),
                const SizedBox(width: 14.0),

                // Name & Amounts
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              goal.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                                letterSpacing: -0.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (goal.isFeatured) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                              decoration: BoxDecoration(
                                color: palette.accentSoft,
                                borderRadius: BorderRadius.circular(6.0),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.star, size: 10, color: palette.accent),
                                  const SizedBox(width: 3.0),
                                  Text(
                                    'On your deck',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: palette.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6.0),
                          ],
                          IconButton(
                            icon: Icon(
                              goal.isFeatured ? Icons.star : Icons.star_border,
                              color: goal.isFeatured ? palette.accent : palette.textSecondary,
                              size: 20,
                            ),
                            tooltip: goal.isFeatured ? 'Featured on deck' : 'Feature on deck',
                            splashRadius: 18,
                            onPressed: () {
                              ref.read(savingsGoalsProvider.notifier).setFeaturedGoal(goal.id);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4.0),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${AppDateUtils.formatCurrency(goal.savedAmount)} / ${AppDateUtils.formatCurrency(target)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.textSecondary,
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                          Text(
                            '${(progress * 100).toInt()}%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: goal.isTargetReached ? palette.success : palette.accent,
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10.0),
            AnimatedProgressBar(
              value: progress,
              height: 4.0,
              colorOverride: goal.isTargetReached ? palette.success : palette.accent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGeneralSavingsRow(
    BuildContext context,
    SavingsGoal goal,
    AppPalette palette,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: palette.border, width: 1.0),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        children: [
          Container(
            width: 36.0,
            height: 36.0,
            decoration: BoxDecoration(
              color: palette.textPrimary.withValues(alpha: 0.06),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(Icons.savings_outlined, size: 18, color: palette.textPrimary),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'General savings',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  'Unassigned savings: ${AppDateUtils.formatCurrency(goal.savedAmount)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textSecondary,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          if (goal.savedAmount > 0)
            TextButton(
              onPressed: () {
                _showMoveToGoalDialog(context);
              },
              child: const Text('Move to a goal', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildAchievedGoalCard(
    BuildContext context,
    SavingsGoal goal,
    AppPalette palette,
  ) {
    final dateStr = goal.achievedAt != null
        ? AppDateUtils.formatDate(goal.achievedAt!)
        : 'Achieved';

    return Container(
      margin: const EdgeInsets.only(top: 8.0),
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: palette.border, width: 1.0),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 20, color: palette.success),
          const SizedBox(width: 10.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  goal.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  'Bought: ${AppDateUtils.formatCurrency(goal.savedAmount)} • $dateStr',
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showMoveToGoalDialog(BuildContext context) {
    final generalGoal = ref.read(generalSavingsGoalProvider);
    final activeGoals = ref.read(activeGoalsProvider);
    if (generalGoal == null || activeGoals.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active goals to move savings to.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => _MoveFromGeneralSavingsDialog(
        generalGoal: generalGoal,
        activeGoals: activeGoals,
      ),
    );
  }
}

// =========================================================================
// GOAL CREATE / EDIT DIALOG
// =========================================================================

class _GoalFormDialog extends ConsumerStatefulWidget {
  final SavingsGoal? existingGoal;

  const _GoalFormDialog({this.existingGoal});

  @override
  ConsumerState<_GoalFormDialog> createState() => _GoalFormDialogState();
}

class _GoalFormDialogState extends ConsumerState<_GoalFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  late String _selectedIconKey;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existingGoal?.name ?? '');
    _targetController = TextEditingController(
      text: widget.existingGoal?.targetAmount != null
          ? widget.existingGoal!.targetAmount!.toStringAsFixed(0)
          : '',
    );
    _selectedIconKey = widget.existingGoal?.iconKey ?? 'laptop';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final name = _nameController.text.trim();
    final target = double.tryParse(_targetController.text.replaceAll(',', '').trim()) ?? 0.0;

    if (widget.existingGoal != null) {
      final updated = widget.existingGoal!.copyWith(
        name: name,
        targetAmount: target,
        iconKey: _selectedIconKey,
      );
      await ref.read(savingsGoalsProvider.notifier).updateGoal(updated);
    } else {
      await ref.read(savingsGoalsProvider.notifier).createGoal(
            name: name,
            targetAmount: target,
            iconKey: _selectedIconKey,
          );
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isEdit = widget.existingGoal != null;

    return AlertDialog(
      title: Text(isEdit ? 'Edit Goal' : 'New Savings Goal'),
      content: SizedBox(
        width: 360.0,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('goal_name_field'),
                  controller: _nameController,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Goal Name',
                    hintText: 'e.g. Laptop, Bike, Trip',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Enter a name';
                    if (v.trim().length > 40) return 'Max 40 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 12.0),
                TextFormField(
                  key: const Key('goal_target_field'),
                  controller: _targetController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Target Amount (₹)',
                    hintText: 'e.g. 10000',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Enter target amount';
                    final val = double.tryParse(v.replaceAll(',', '').trim());
                    if (val == null || val <= 0) return 'Enter a valid amount > 0';
                    return null;
                  },
                ),
                const SizedBox(height: 16.0),
                Text(
                  'Choose Icon',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 8.0),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: [
                    for (final entry in kGoalIconOptions)
                      InkWell(
                        onTap: () => setState(() => _selectedIconKey = entry.key),
                        borderRadius: BorderRadius.circular(8.0),
                        child: Container(
                          width: 36.0,
                          height: 36.0,
                          decoration: BoxDecoration(
                            color: _selectedIconKey == entry.key
                                ? palette.accent
                                : palette.card,
                            borderRadius: BorderRadius.circular(8.0),
                            border: Border.all(
                              color: _selectedIconKey == entry.key
                                  ? palette.accent
                                  : palette.border,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            entry.value,
                            size: 18.0,
                            color: _selectedIconKey == entry.key
                                ? palette.onAccent
                                : palette.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('save_goal_button'),
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: palette.accent,
            foregroundColor: palette.onAccent,
          ),
          child: Text(isEdit ? 'Save Changes' : 'Create Goal'),
        ),
      ],
    );
  }
}

// =========================================================================
// ADD MONEY SHEET
// =========================================================================

class _AddMoneyToGoalSheet extends ConsumerStatefulWidget {
  final SavingsGoal goal;
  final double? initialAmount;

  const _AddMoneyToGoalSheet({
    required this.goal,
    this.initialAmount,
  });

  @override
  ConsumerState<_AddMoneyToGoalSheet> createState() => _AddMoneyToGoalSheetState();
}

class _AddMoneyToGoalSheetState extends ConsumerState<_AddMoneyToGoalSheet> {
  late final TextEditingController _amountController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.initialAmount != null && widget.initialAmount! > 0
          ? widget.initialAmount!.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0.0;
    if (amount <= 0) {
      setState(() => _error = 'Enter a valid amount greater than 0');
      return;
    }

    final remaining = ref.read(currentMonthRemainingBalanceProvider);
    if (amount > remaining && remaining > 0) {
      setState(() => _error = 'Cannot add more than remaining balance (${AppDateUtils.formatCurrency(remaining)})');
      return;
    }

    try {
      await ref.read(savingsGoalsProvider.notifier).addMoneyToGoal(
            goalId: widget.goal.id,
            amount: amount,
          );
      Haptics.success();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() => _error = 'Failed to add money: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final remaining = ref.watch(currentMonthRemainingBalanceProvider);

    return Padding(
      padding: EdgeInsets.only(
        left: 20.0,
        right: 20.0,
        top: 20.0,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20.0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Add to ${widget.goal.name}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4.0),
          Text(
            'Takes money from this month\'s remaining balance (${AppDateUtils.formatCurrency(remaining)}).',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 16.0),
          TextField(
            key: const Key('add_money_amount_field'),
            controller: _amountController,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              prefixText: '₹ ',
              labelText: 'Amount to Add',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 16.0),
          ElevatedButton(
            key: const Key('confirm_add_money_button'),
            onPressed: _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: palette.onAccent,
              padding: const EdgeInsets.symmetric(vertical: 12.0),
            ),
            child: const Text('Add Money', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// GOAL DETAIL SHEET
// =========================================================================

class _GoalDetailSheet extends ConsumerWidget {
  final String goalId;

  const _GoalDetailSheet({required this.goalId});

  static Future<void> show(BuildContext context, String goalId) {
    return showAdaptiveSheet(
      context: context,
      builder: (ctx) => _GoalDetailSheet(goalId: goalId),
    );
  }

  Future<void> _confirmTakeOut(BuildContext context, WidgetRef ref, SavingsGoal goal) async {
    final amountController = TextEditingController();
    final confirm = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Take out from ${goal.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Take money out of ${goal.name}? It goes back to this month\'s remaining balance.\n\nAvailable: ${AppDateUtils.formatCurrency(goal.savedAmount)}',
            ),
            const SizedBox(height: 12.0),
            TextField(
              controller: amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                prefixText: '₹ ',
                labelText: 'Amount to Take Out',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = double.tryParse(amountController.text.replaceAll(',', '').trim());
              Navigator.of(ctx).pop(val);
            },
            child: const Text('Take out'),
          ),
        ],
      ),
    );

    if (confirm != null && confirm > 0) {
      if (confirm > goal.savedAmount) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cannot take out more than saved.')),
          );
        }
        return;
      }
      await ref.read(savingsGoalsProvider.notifier).takeMoneyOutFromGoal(
            goalId: goal.id,
            amount: confirm,
          );
      Haptics.light();
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, SavingsGoal goal) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Goal'),
        content: Text(
          'Delete "${goal.name}"?\n\nIts saved money (${AppDateUtils.formatCurrency(goal.savedAmount)}) will safely move to General savings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: context.palette.danger),
            child: const Text('Delete Goal'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(savingsGoalsProvider.notifier).deleteGoal(goal.id);
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final goals = ref.watch(savingsGoalsProvider).value ?? [];
    final goal = goals.firstWhere((g) => g.id == goalId, orElse: () => goals.first);
    final generalGoal = ref.watch(generalSavingsGoalProvider);
    final allTxs = ref.watch(allTransactionsProvider).value ?? [];
    final goalHistory = allTxs.where((t) => t.goalId == goal.id).toList();

    final target = goal.targetAmount ?? 0.0;
    final progress = goal.progress;
    final isReached = goal.isTargetReached;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 10.0),
                  width: 40.0,
                  height: 4.0,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2.0),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20.0),
                  children: [
                    // Big Ring Centerpiece
                    Center(
                      child: CardProgressRing(
                        progress: isReached ? 1.0 : progress,
                        size: 110.0,
                        strokeWidth: 12.0,
                        trackColor: palette.border,
                        progressColor: isReached ? palette.success : palette.accent,
                        centerChild: Icon(
                          isReached ? Icons.check : getGoalIconData(goal.iconKey),
                          size: 36,
                          color: isReached ? palette.success : palette.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14.0),

                    // Goal Title & Target
                    Center(
                      child: Text(
                        goal.name,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    Center(
                      child: Text(
                        '${AppDateUtils.formatCurrency(goal.savedAmount)} of ${AppDateUtils.formatCurrency(target)}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20.0),

                    // Actions Bar: Add, Move from general, Take out, Edit, Delete
                    Wrap(
                      spacing: 8.0,
                      runSpacing: 8.0,
                      alignment: WrapAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => GoalsSheet.showAddMoneySheet(context, goal),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: palette.onAccent,
                          ),
                        ),
                        if (generalGoal != null && generalGoal.savedAmount > 0)
                          OutlinedButton(
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (ctx) => _MoveFromGeneralSavingsDialog(
                                  generalGoal: generalGoal,
                                  activeGoals: [goal],
                                ),
                              );
                            },
                            child: const Text('Move from General'),
                          ),
                        if (goal.savedAmount > 0)
                          OutlinedButton(
                            onPressed: () => _confirmTakeOut(context, ref, goal),
                            child: const Text('Take out'),
                          ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: 'Edit goal',
                          onPressed: () => GoalsSheet.showEditGoalDialog(context, goal),
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline, color: palette.danger),
                          tooltip: 'Delete goal',
                          onPressed: () => _confirmDelete(context, ref, goal),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24.0),
                    const Divider(),
                    const SizedBox(height: 12.0),

                    // Contributions & Withdrawals History
                    Text(
                      'History',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8.0),
                    if (goalHistory.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16.0),
                        child: Text(
                          'No transactions recorded for this goal yet.',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      )
                    else
                      for (final tx in goalHistory)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            tx.txType == 'goal_in'
                                ? Icons.arrow_downward
                                : (tx.txType == 'goal_out'
                                    ? Icons.arrow_upward
                                    : Icons.check_circle_outline),
                            color: tx.txType == 'goal_in'
                                ? palette.accent
                                : (tx.txType == 'goal_out'
                                    ? palette.success
                                    : palette.textPrimary),
                            size: 18,
                          ),
                          title: Text(
                            tx.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            AppDateUtils.formatDate(tx.txDate),
                            style: TextStyle(fontSize: 11, color: palette.textSecondary),
                          ),
                          trailing: Text(
                            AppDateUtils.formatCurrency(tx.amount),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// =========================================================================
// MOVE FROM GENERAL SAVINGS DIALOG
// =========================================================================

class _MoveFromGeneralSavingsDialog extends ConsumerStatefulWidget {
  final SavingsGoal generalGoal;
  final List<SavingsGoal> activeGoals;

  const _MoveFromGeneralSavingsDialog({
    required this.generalGoal,
    required this.activeGoals,
  });

  @override
  ConsumerState<_MoveFromGeneralSavingsDialog> createState() =>
      _MoveFromGeneralSavingsDialogState();
}

class _MoveFromGeneralSavingsDialogState
    extends ConsumerState<_MoveFromGeneralSavingsDialog> {
  late String _selectedTargetId;
  final _amountController = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedTargetId = widget.activeGoals.first.id;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0.0;
    if (amount <= 0) {
      setState(() => _error = 'Enter an amount > 0');
      return;
    }
    if (amount > widget.generalGoal.savedAmount) {
      setState(() => _error = 'Cannot exceed General balance (${AppDateUtils.formatCurrency(widget.generalGoal.savedAmount)})');
      return;
    }

    try {
      await ref.read(savingsGoalsProvider.notifier).moveFromGeneralSavings(
            toGoalId: _selectedTargetId,
            amount: amount,
          );
      Haptics.success();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() => _error = 'Failed to move: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AlertDialog(
      title: const Text('Move from General Savings'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Available in General Savings: ${AppDateUtils.formatCurrency(widget.generalGoal.savedAmount)}',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 12.0),
          DropdownButtonFormField<String>(
            initialValue: _selectedTargetId,
            decoration: const InputDecoration(labelText: 'Destination Goal'),
            items: [
              for (final g in widget.activeGoals)
                DropdownMenuItem(value: g.id, child: Text(g.name)),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _selectedTargetId = val);
            },
          ),
          const SizedBox(height: 12.0),
          TextField(
            controller: _amountController,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              prefixText: '₹ ',
              labelText: 'Amount to Move',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Move Money'),
        ),
      ],
    );
  }
}
