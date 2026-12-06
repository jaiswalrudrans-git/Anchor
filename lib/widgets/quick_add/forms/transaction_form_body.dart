import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/categories.dart';
import '../../../core/constants/dimens.dart';
import '../../../core/constants/theme.dart';
import '../../../core/design/app_icons.dart';
import '../../../core/utils/category_guesser.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/expense_utils.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/utils/recent_items_helper.dart';
import '../../../models/expense_transaction.dart';
import '../../../models/savings_goal.dart';
import '../../../providers/expenses_providers.dart';
import '../../../screens/expenses/widgets/goals_sheet.dart';

typedef LogTransactionForm = TransactionFormBody;

/// Reusable amount-first form body for logging an expense transaction.
/// Shared between `AddTransactionSheet` and `QuickAddSheet`.
class TransactionFormBody extends ConsumerStatefulWidget {
  final TextEditingController amountController;
  final TextEditingController titleController;
  final String account; // 'debit' | 'credit'
  final ValueChanged<String>? onAccountChanged;
  final String txType; // 'spent' | 'received' | 'saved' | 'credit_payment'
  final ValueChanged<String> onTxTypeChanged;
  final String category;
  final ValueChanged<String> onCategoryChanged;
  final String? selectedGoalId;
  final ValueChanged<String?>? onGoalIdChanged;
  final DateTime? selectedDate;
  final ValueChanged<DateTime>? onDateChanged;
  final VoidCallback? onSubmit;
  final ValueChanged<bool>? onValidityChanged;
  final bool showSubmitButton;
  final bool isSubmitting;

  const TransactionFormBody({
    super.key,
    required this.amountController,
    required this.titleController,
    this.account = ExpenseAccount.debit,
    this.onAccountChanged,
    required this.txType,
    required this.onTxTypeChanged,
    required this.category,
    required this.onCategoryChanged,
    this.selectedGoalId,
    this.onGoalIdChanged,
    this.selectedDate,
    this.onDateChanged,
    this.onSubmit,
    this.onValidityChanged,
    this.showSubmitButton = false,
    this.isSubmitting = false,
  });

  @override
  ConsumerState<TransactionFormBody> createState() =>
      _TransactionFormBodyState();
}

class _TransactionFormBodyState extends ConsumerState<TransactionFormBody> {
  Timer? _debounceTimer;
  bool _isManualOverride = false;
  bool _isAutoGuessed = false;
  String? _mixedHint;
  late DateTime _currentDate;
  bool? _lastReportedValidity;

  final FocusNode _amountFocusNode = FocusNode();
  final FocusNode _titleFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _currentDate = widget.selectedDate ?? DateTime.now();
    widget.titleController.addListener(_onTitleChanged);
    widget.amountController.addListener(_onAmountChanged);
  }

  @override
  void didUpdateWidget(TransactionFormBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDate != widget.selectedDate &&
        widget.selectedDate != null) {
      _currentDate = widget.selectedDate!;
    }
    if (oldWidget.account != widget.account || oldWidget.txType != widget.txType) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyValidity();
      });
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    widget.titleController.removeListener(_onTitleChanged);
    widget.amountController.removeListener(_onAmountChanged);
    _amountFocusNode.dispose();
    _titleFocusNode.dispose();
    super.dispose();
  }

  void _onAmountChanged() {
    setState(() {});
    _notifyValidity();
  }

  void _onTitleChanged() {
    _notifyValidity();
    if (_isManualOverride || widget.txType != 'spent') return;

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      final history = ref.read(allTransactionsProvider).value ?? [];
      final result = CategoryGuesser.guess(
        title: widget.titleController.text,
        history: history,
      );

      setState(() {
        if (result.isMixed) {
          _mixedHint = result.hint;
        } else {
          _mixedHint = null;
        }

        if (result.isAuto && result.category != null) {
          _isAutoGuessed = true;
          widget.onCategoryChanged(result.category!);
        } else if (!result.isMixed) {
          _isAutoGuessed = false;
        }
      });
    });
  }

  void _onCategorySelected(String cat) {
    setState(() {
      _isManualOverride = true;
      _isAutoGuessed = false;
      _mixedHint = null;
    });
    widget.onCategoryChanged(cat);
  }

  void _onRecentItemTapped(RecentExpenseItem item) {
    widget.titleController.text = item.title;
    widget.onCategoryChanged(item.category);
    setState(() {
      _isManualOverride = true;
      _isAutoGuessed = false;
      _mixedHint = null;
    });

    // Only fill amount if empty - never overwrite typed amount
    if (widget.amountController.text.trim().isEmpty) {
      widget.amountController.text = item.lastAmount.toStringAsFixed(
        item.lastAmount == item.lastAmount.roundToDouble() ? 0 : 2,
      );
    }
  }

  double get _parsedAmount {
    final clean = widget.amountController.text.replaceAll(',', '').trim();
    return double.tryParse(clean) ?? 0.0;
  }

  bool _computeIsValid(double outstanding) {
    if (_parsedAmount <= 0) return false;
    if (widget.account == ExpenseAccount.credit &&
        widget.txType == 'credit_payment') {
      if (outstanding <= 0.005) return false;
      if (_parsedAmount > outstanding + 0.005) return false;
      return true;
    }
    if (widget.txType == 'spent') {
      return widget.titleController.text.trim().isNotEmpty ||
          widget.category.isNotEmpty;
    }
    return true;
  }

  void _notifyValidity() {
    if (widget.onValidityChanged == null) return;
    final outstanding = ref.read(totalCreditOutstandingProvider);
    final valid = _computeIsValid(outstanding);
    if (_lastReportedValidity != valid) {
      _lastReportedValidity = valid;
      widget.onValidityChanged!(valid);
    }
  }

  String _formatEditableAmount(double val) {
    final fixed = val == val.roundToDouble()
        ? val.toStringAsFixed(0)
        : val.toStringAsFixed(2);
    return MoneyFormat.formatIndianString(fixed);
  }

  String _submitButtonLabel() {
    final formatted = _parsedAmount > 0
        ? MoneyFormat.formatIndianString(
            widget.amountController.text.replaceAll(',', '').trim(),
          )
        : '';

    if (widget.account == ExpenseAccount.credit) {
      if (widget.txType == 'credit_payment') {
        return _parsedAmount > 0 ? 'Pay ₹$formatted' : 'Pay bill';
      }
      return _parsedAmount > 0 ? 'Log ₹$formatted on credit' : 'Log on credit';
    }
    return _parsedAmount > 0 ? 'Log ₹$formatted' : 'Log Transaction';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final activeGoals = ref.watch(activeGoalsProvider);
    final generalGoal = ref.watch(generalSavingsGoalProvider);
    final recentItems = ref.watch(recentSpentItemsProvider);
    final outstanding = ref.watch(totalCreditOutstandingProvider);
    final debitRemaining = ref.watch(currentMonthRemainingBalanceProvider);

    final isCredit = widget.account == ExpenseAccount.credit;
    final isCreditPayment = isCredit && widget.txType == 'credit_payment';
    final isGoalType =
        !isCredit && (widget.txType == 'saved' || widget.txType == 'goal');
    final isPurchaseFlow = widget.txType == 'spent';
    final isValid = _computeIsValid(outstanding);

    final exceedsOutstanding = isCreditPayment &&
        outstanding > 0.005 &&
        _parsedAmount > outstanding + 0.005;
    final exceedsDebitBalance = isCreditPayment &&
        !exceedsOutstanding &&
        _parsedAmount > 0 &&
        outstanding > 0.005 &&
        _parsedAmount > debitRemaining;

    final categories = [
      ExpenseCategories.food,
      ExpenseCategories.travel,
      ExpenseCategories.collegeStudy,
      ExpenseCategories.gymDiet,
      ExpenseCategories.personal,
      ExpenseCategories.general,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 0. Top Account Segmented Control (Debit | Credit)
        Container(
          key: const Key('account_type_toggle'),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: AppDimens.borderRadiusSm,
            border: Border.all(
              color: palette.border,
              width: AppDimens.hairline,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildTypeSegment(
                  key: const Key('account_segment_debit'),
                  title: 'Debit',
                  isSelected: !isCredit,
                  onTap: () {
                    widget.onAccountChanged?.call(ExpenseAccount.debit);
                    if (widget.txType == 'credit_payment') {
                      widget.onTxTypeChanged('spent');
                    }
                  },
                  palette: palette,
                ),
              ),
              Container(width: 1, height: 28, color: palette.border),
              Expanded(
                child: _buildTypeSegment(
                  key: const Key('account_segment_credit'),
                  title: 'Credit',
                  isSelected: isCredit,
                  onTap: () {
                    widget.onAccountChanged?.call(ExpenseAccount.credit);
                    if (widget.txType != 'spent' &&
                        widget.txType != 'credit_payment') {
                      widget.onTxTypeChanged('spent');
                    }
                  },
                  palette: palette,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 1. Type Segmented Control:
        //    Debit -> Spent | Received | Goal
        //    Credit -> Credit taken | Credit paid
        Container(
          key: const Key('transaction_type_toggle'),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: AppDimens.borderRadiusSm,
            border: Border.all(
              color: palette.border,
              width: AppDimens.hairline,
            ),
          ),
          child: isCredit
              ? Row(
                  children: [
                    Expanded(
                      child: _buildTypeSegment(
                        key: const Key('tx_type_credit_taken'),
                        title: 'Credit taken',
                        isSelected: widget.txType == 'spent',
                        onTap: () {
                          setState(() => _isManualOverride = false);
                          widget.onTxTypeChanged('spent');
                        },
                        palette: palette,
                      ),
                    ),
                    Container(width: 1, height: 28, color: palette.border),
                    Expanded(
                      child: _buildTypeSegment(
                        key: const Key('tx_type_credit_paid'),
                        title: 'Credit paid',
                        isSelected: widget.txType == 'credit_payment',
                        onTap: () {
                          widget.onTxTypeChanged('credit_payment');
                        },
                        palette: palette,
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: _buildTypeSegment(
                        title: 'Spent',
                        isSelected: widget.txType == 'spent',
                        onTap: () {
                          setState(() => _isManualOverride = false);
                          widget.onTxTypeChanged('spent');
                        },
                        palette: palette,
                      ),
                    ),
                    Container(width: 1, height: 28, color: palette.border),
                    Expanded(
                      child: _buildTypeSegment(
                        title: 'Received',
                        isSelected: widget.txType == 'received',
                        onTap: () {
                          widget.onTxTypeChanged('received');
                        },
                        palette: palette,
                      ),
                    ),
                    Container(width: 1, height: 28, color: palette.border),
                    Expanded(
                      child: _buildTypeSegment(
                        title: 'Goal',
                        isSelected: isGoalType,
                        onTap: () {
                          widget.onTxTypeChanged('saved');
                        },
                        palette: palette,
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),

        // 2. Amount field first: Autofocused, large centered (32 sp, ₹ prefix, Indian grouping)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: AppDimens.borderRadiusSm,
            border: Border.all(
              color: exceedsOutstanding ? palette.danger : palette.border,
              width: exceedsOutstanding ? 1.5 : AppDimens.hairline,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '₹',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: isCredit ? palette.dataCredit : palette.accent,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: IntrinsicWidth(
                  child: TextFormField(
                    key: const Key('transaction_amount_field'),
                    controller: widget.amountController,
                    focusNode: _amountFocusNode,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [IndianGroupingInputFormatter()],
                    onFieldSubmitted: (_) {
                      _titleFocusNode.requestFocus();
                    },
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: palette.textMuted.withValues(alpha: 0.5),
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Helper, Pay full chip & warnings for Credit paid
        if (isCreditPayment) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                outstanding > 0.005
                    ? (exceedsOutstanding
                        ? 'Exceeds ${AppDateUtils.formatCurrency(outstanding)} owed'
                        : 'You owe ${AppDateUtils.formatCurrency(outstanding)}')
                    : 'Nothing to repay',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: exceedsOutstanding
                      ? palette.danger
                      : palette.textSecondary,
                ),
              ),
              if (outstanding > 0.005)
                InkWell(
                  key: const Key('pay_full_credit_chip'),
                  onTap: () {
                    widget.amountController.text =
                        _formatEditableAmount(outstanding);
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.35),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      'Pay full ₹${_formatEditableAmount(outstanding)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (exceedsDebitBalance) ...[
            const SizedBox(height: 6),
            Text(
              'This takes your debit balance below zero.',
              key: const Key('credit_paid_over_debit_warning'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.warning,
              ),
            ),
          ],
          const SizedBox(height: 14),
          // Optional note field for Credit paid
          TextFormField(
            key: const Key('transaction_title_field'),
            controller: widget.titleController,
            focusNode: _titleFocusNode,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => isValid ? widget.onSubmit?.call() : null,
            autocorrect: false,
            style: TextStyle(fontSize: 14, color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: 'Which bill? e.g. November statement',
              hintStyle: TextStyle(fontSize: 14, color: palette.textMuted),
            ),
          ),
          const SizedBox(height: 12),
        ] else if (isGoalType) ...[
          const SizedBox(height: 16),
          Text(
            'Select Goal',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: [
              for (final g in activeGoals)
                _buildGoalChip(
                  goal: g,
                  isSelected: widget.selectedGoalId == g.id,
                  onTap: () => widget.onGoalIdChanged?.call(g.id),
                  palette: palette,
                ),
              if (generalGoal != null)
                _buildGoalChip(
                  goal: generalGoal,
                  isSelected: widget.selectedGoalId == generalGoal.id ||
                      widget.selectedGoalId == null,
                  onTap: () => widget.onGoalIdChanged?.call(generalGoal.id),
                  palette: palette,
                ),
            ],
          ),
          const SizedBox(height: 16),
        ] else ...[
          const SizedBox(height: 16),
          // 3. Name field (placeholder "What was it for?")
          TextFormField(
            key: const Key('transaction_title_field'),
            controller: widget.titleController,
            focusNode: _titleFocusNode,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => widget.onSubmit?.call(),
            autocorrect: false,
            style: TextStyle(fontSize: 14, color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: 'What was it for?',
              hintStyle: TextStyle(fontSize: 14, color: palette.textMuted),
            ),
          ),
          const SizedBox(height: 16),

          // 4. Category Chips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Category',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              if (_mixedHint != null)
                Text(
                  _mixedHint!,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.warning,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: categories.map((cat) {
              final isSelected = widget.category == cat;
              return InkWell(
                onTap: () => _onCategorySelected(cat),
                borderRadius: AppDimens.borderRadiusSm,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? palette.selectedFill : palette.card,
                    borderRadius: AppDimens.borderRadiusSm,
                    border: Border.all(
                      color: isSelected ? palette.accent : palette.border,
                      width: isSelected ? 1.5 : AppDimens.hairline,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        getExpenseCategoryIcon(cat),
                        size: 14,
                        color: isSelected
                            ? palette.onSelected
                            : palette.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        cat,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? palette.onSelected
                              : palette.textPrimary,
                        ),
                      ),
                      if (isSelected && _isAutoGuessed) ...[
                        const SizedBox(width: 4),
                        Container(
                          key: const Key('auto_category_tag'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Auto',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: palette.onAccent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // 5. Recent items row directly below category chips (for Spent & Credit taken)
          if (isPurchaseFlow && recentItems.isNotEmpty) ...[
            Text(
              'Recent',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recentItems.length,
                separatorBuilder: (context, index) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final item = recentItems[index];
                  final displayTitle = item.title.length > 14
                      ? '${item.title.substring(0, 14)}…'
                      : item.title;

                  return InkWell(
                    onTap: () => _onRecentItemTapped(item),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.border, width: 1.0),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            getExpenseCategoryIcon(item.category),
                            size: 13,
                            color: palette.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            displayTitle,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '₹${item.lastAmount.toInt()}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: palette.accent,
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],

        // 6. Date chip (Today default, Yesterday / Pick date)
        Row(
          children: [
            InkWell(
              key: const Key('transaction_date_chip'),
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.border, width: 1.0),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      AppIcons.calendar,
                      size: 14,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _formatDateLabel(_currentDate),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // Captions for Credit modes
        if (isCredit) ...[
          const SizedBox(height: 10),
          Text(
            isCreditPayment
                ? 'Reduces what you owe and your debit balance.'
                : 'Adds to what you owe. Your debit balance is not affected.',
            style: TextStyle(
              fontSize: 11,
              color: palette.textSecondary,
            ),
          ),
        ],

        // 7. Optional Submit Button (used in AddTransactionSheet)
        if (widget.showSubmitButton) ...[
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              key: const Key('save_transaction_button'),
              onPressed:
                  (isValid && !widget.isSubmitting) ? widget.onSubmit : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: isCredit && !isCreditPayment
                    ? palette.dataCredit
                    : palette.accent,
                foregroundColor: palette.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: widget.isSubmitting
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          palette.onAccent,
                        ),
                      ),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _submitButtonLabel(),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                      ),
                    ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTypeSegment({
    Key? key,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
    required AppPalette palette,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: AppDimens.borderRadiusSm,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 6.0),
        decoration: BoxDecoration(
          color: isSelected ? palette.selectedFill : Colors.transparent,
          borderRadius: AppDimens.borderRadiusSm,
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? palette.onSelected : palette.textSecondary,
              ),
              maxLines: 1,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGoalChip({
    required SavingsGoal goal,
    required bool isSelected,
    required VoidCallback onTap,
    required AppPalette palette,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? palette.selectedFill : palette.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? palette.accent : palette.border,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              goal.isGeneral
                  ? AppIcons.savings
                  : getGoalIconData(goal.iconKey),
              size: 14,
              color: isSelected ? palette.onSelected : palette.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              goal.name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? palette.onSelected : palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    if (target == today) return 'Today';
    if (target == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return AppDateUtils.formatDate(date);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _currentDate,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _currentDate = picked);
      widget.onDateChanged?.call(picked);
    }
  }
}
