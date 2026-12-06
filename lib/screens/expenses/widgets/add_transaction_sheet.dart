import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/categories.dart';
import '../../../core/constants/dimens.dart';
import '../../../core/constants/theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../models/expense_transaction.dart';
import '../../../providers/expenses_providers.dart';
import '../../../providers/notification_providers.dart';
import '../../../widgets/quick_add/forms/transaction_form_body.dart';

/// Helper to open the AddTransactionSheet adaptively.
Future<void> showAddTransactionSheet(
  BuildContext context, {
  DateTime? initialDate,
  String? initialAccount,
  String? initialTxType,
}) {
  return AddTransactionSheet.show(
    context,
    initialDate: initialDate,
    initialAccount: initialAccount,
    initialTxType: initialTxType,
  );
}

/// Modal bottom sheet or dialog to log a new transaction.
/// Reuses the unified `TransactionFormBody`.
class AddTransactionSheet extends ConsumerStatefulWidget {
  final DateTime? initialDate;
  final String? initialAccount;
  final String? initialTxType;

  const AddTransactionSheet({
    super.key,
    this.initialDate,
    this.initialAccount,
    this.initialTxType,
  });

  /// Opens the AddTransactionSheet as an adaptive bottom sheet on mobile or dialog on desktop.
  static Future<void> show(
    BuildContext context, {
    DateTime? initialDate,
    String? initialAccount,
    String? initialTxType,
  }) {
    final isDesktop = !Breakpoints.isCompact(context);

    if (isDesktop) {
      return showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Theme.of(ctx).colorScheme.surface,
          shape: RoundedRectangleBorder(borderRadius: AppDimens.borderRadiusMd),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: Breakpoints.maxSheetDialogWidth,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: AddTransactionSheet(
                initialDate: initialDate,
                initialAccount: initialAccount,
                initialTxType: initialTxType,
              ),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusLg),
        ),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
          child: AddTransactionSheet(
            initialDate: initialDate,
            initialAccount: initialAccount,
            initialTxType: initialTxType,
          ),
        ),
      ),
    );
  }

  @override
  ConsumerState<AddTransactionSheet> createState() =>
      _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<AddTransactionSheet> {
  final _amountController = TextEditingController();
  final _titleController = TextEditingController();

  late String _account;
  late String _txType; // 'spent' | 'received' | 'saved' | 'credit_payment'
  String _category = ExpenseCategories.food;
  String? _selectedGoalId;
  late DateTime _selectedDate;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _account = widget.initialAccount ?? ref.read(lastAccountProvider);
    _txType = widget.initialTxType ?? 'spent';
    if (_account == ExpenseAccount.credit &&
        _txType != 'spent' &&
        _txType != 'credit_payment') {
      _txType = 'spent';
    }
    if (widget.initialAccount == null) {
      _loadSavedAccount();
    }
  }

  Future<void> _loadSavedAccount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(LastAccountNotifier.prefKey);
      if (mounted &&
          (saved == ExpenseAccount.credit || saved == ExpenseAccount.debit) &&
          saved != _account) {
        setState(() {
          _account = saved!;
          if (_account == ExpenseAccount.credit &&
              _txType != 'spent' &&
              _txType != 'credit_payment') {
            _txType = 'spent';
          }
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final rawAmount = _amountController.text.replaceAll(',', '').trim();
    final amount = double.tryParse(rawAmount) ?? 0.0;
    if (amount <= 0 || _isSubmitting) return;

    if (_account == ExpenseAccount.credit && _txType == 'credit_payment') {
      final outstanding = ref.read(totalCreditOutstandingProvider);
      if (outstanding <= 0.005 || amount > outstanding + 0.005) return;
    }

    setState(() => _isSubmitting = true);
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      ExpenseTransaction? loggedTx;

      if (_account == ExpenseAccount.debit && _txType == 'saved') {
        // Goal contribution
        final goals = ref.read(savingsGoalsProvider).value ?? [];
        final targetGoal = _selectedGoalId != null
            ? goals.firstWhere(
                (g) => g.id == _selectedGoalId,
                orElse: () => goals.first,
              )
            : (ref.read(generalSavingsGoalProvider) ?? goals.first);

        await ref.read(savingsGoalsProvider.notifier).addMoneyToGoal(
              goalId: targetGoal.id,
              amount: amount,
              txDate: _selectedDate,
            );
      } else {
        final String title;
        final String category;
        if (_txType == 'credit_payment') {
          title = _titleController.text.trim().isEmpty
              ? 'Credit paid'
              : _titleController.text.trim();
          category = ExpenseCategories.general;
        } else {
          title = _titleController.text.trim().isEmpty
              ? (_txType == 'received' ? 'Received' : _category)
              : _titleController.text.trim();
          category = _category;
        }

        loggedTx = await ref
            .read(allTransactionsProvider.notifier)
            .logTransactionWithAccount(
              title: title,
              category: category,
              amount: amount,
              txType: _txType,
              account: _account,
              txDate: _selectedDate,
            );
      }

      // Resync daily expense reminder for today once logged
      try {
        ref.read(notificationDebouncedSyncProvider)();
      } catch (_) {}

      if (mounted) {
        Navigator.of(context).pop();

        final snackMessage = switch ((_account, _txType)) {
          (ExpenseAccount.credit, 'credit_payment') => 'Credit bill paid',
          (ExpenseAccount.credit, _) => 'Credit purchase logged',
          (_, 'saved') => 'Added to goal',
          (_, 'received') => 'Income logged',
          _ => 'Expense logged',
        };

        scaffoldMessenger.clearSnackBars();
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text(snackMessage),
            duration: const Duration(seconds: 4),
            action: loggedTx != null
                ? SnackBarAction(
                    label: 'Undo',
                    onPressed: () {
                      ref
                          .read(allTransactionsProvider.notifier)
                          .deleteTransaction(loggedTx!);
                    },
                  )
                : null,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(content: Text('Failed to log: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      key: const Key('add_transaction_sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Log Transaction',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            IconButton(
              icon: Icon(Icons.close, size: 20, color: palette.textSecondary),
              splashRadius: 18,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 16),

        TransactionFormBody(
          amountController: _amountController,
          titleController: _titleController,
          account: _account,
          onAccountChanged: (acc) {
            setState(() => _account = acc);
            ref.read(lastAccountProvider.notifier).setAccount(acc);
          },
          txType: _txType,
          onTxTypeChanged: (type) => setState(() => _txType = type),
          category: _category,
          onCategoryChanged: (cat) => setState(() => _category = cat),
          selectedGoalId: _selectedGoalId,
          onGoalIdChanged: (id) => setState(() => _selectedGoalId = id),
          selectedDate: _selectedDate,
          onDateChanged: (d) => setState(() => _selectedDate = d),
          onSubmit: _handleSubmit,
          showSubmitButton: true,
          isSubmitting: _isSubmitting,
        ),
      ],
    );
  }
}
