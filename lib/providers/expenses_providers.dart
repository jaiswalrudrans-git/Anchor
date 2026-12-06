import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/categories.dart';
import '../core/utils/app_log.dart';
import '../core/utils/credit_math.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/recent_items_helper.dart';
import '../models/credit_settings.dart';
import '../models/expense_month_summary.dart';
import '../models/expense_settings.dart';
import '../models/expense_transaction.dart';
import '../models/savings_goal.dart';
import 'notification_providers.dart';

const _uuid = Uuid();

// =========================================================================
// 1. EXPENSE SETTINGS NOTIFIER & PROVIDER
// =========================================================================

class ExpenseSettingsNotifier extends AsyncNotifier<ExpenseSettings?> {
  SupabaseClient? get _supabase {
    try {
      if (Supabase.instance.isInitialized) {
        return Supabase.instance.client;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<ExpenseSettings?> build() async {
    return _fetchOrCreateSettings();
  }

  Future<ExpenseSettings?> _fetchOrCreateSettings() async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return null;

    final currentMonth = AppDateUtils.monthKey(DateTime.now());

    try {
      final res = await client
          .from('expense_settings')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (res != null) {
        return ExpenseSettings.fromJson(res);
      }

      // Seed default settings row if missing
      final defaultSettings = ExpenseSettings(
        userId: user.id,
        monthlyAllowance: 0.0,
        totalSavings: 0.0,
        lastResetMonth: currentMonth,
      );

      await client.from('expense_settings').insert(defaultSettings.toJson());
      return defaultSettings;
    } catch (e) {
      AppLog.e('ExpenseSettingsNotifier._fetchOrCreateSettings error', e);
      return null;
    }
  }

  Future<void> refreshSettings() async {
    state = const AsyncLoading();
    state = AsyncData(await _fetchOrCreateSettings());
  }

  Future<void> updateAllowance(double newAllowance) async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    final current = state.value;
    if (client == null || user == null || current == null) {
      if (current != null) {
        state = AsyncData(current.copyWith(monthlyAllowance: newAllowance));
        return;
      }
      throw StateError(
        'Cannot update allowance: unauthenticated or uninitialized',
      );
    }

    if (newAllowance < 0) {
      throw ArgumentError('Allowance cannot be negative');
    }

    final updated = current.copyWith(monthlyAllowance: newAllowance);
    state = AsyncData(updated);

    try {
      await client
          .from('expense_settings')
          .update({'monthly_allowance': newAllowance})
          .eq('user_id', user.id);
    } catch (e) {
      state = AsyncData(current);
      AppLog.e('updateAllowance failed', e);
      rethrow;
    }
  }

  Future<void> adjustSavings(double delta) async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    final current = state.value;
    if (current == null) return;

    final newSavings = max(0.0, current.totalSavings + delta);
    final updated = current.copyWith(totalSavings: newSavings);
    state = AsyncData(updated);

    if (client != null && user != null) {
      try {
        await client
          .from('expense_settings')
          .update({'total_savings': newSavings})
          .eq('user_id', user.id);
      } catch (e) {
        state = AsyncData(current);
        AppLog.e('adjustSavings failed', e);
        rethrow;
      }
    }
  }
}

final expenseSettingsProvider =
    AsyncNotifierProvider<ExpenseSettingsNotifier, ExpenseSettings?>(() {
      return ExpenseSettingsNotifier();
    });

// =========================================================================
// 1b. CREDIT SETTINGS & LAST ACCOUNT PREFERENCE PROVIDERS
// =========================================================================

class CreditSettingsNotifier extends AsyncNotifier<CreditSettings?> {
  SupabaseClient? get _supabase {
    try {
      if (Supabase.instance.isInitialized) {
        return Supabase.instance.client;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<CreditSettings?> build() async {
    return _fetchSettings();
  }

  Future<CreditSettings?> _fetchSettings() async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return null;

    try {
      final res = await client
          .from('credit_settings')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      if (res == null) return null;
      return CreditSettings.fromJson(res);
    } catch (e) {
      AppLog.e('CreditSettingsNotifier._fetchSettings error', e);
      return null;
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = AsyncData(await _fetchSettings());
  }

  Future<void> saveSettings({
    double? creditLimit,
    int? billDueDay,
  }) async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    final userId = user?.id ?? state.value?.userId ?? 'local_user';

    if (creditLimit != null && creditLimit <= 0) {
      throw ArgumentError('Credit limit must be greater than zero');
    }
    if (billDueDay != null && (billDueDay < 1 || billDueDay > 31)) {
      throw ArgumentError('Bill due day must be between 1 and 31');
    }

    final prev = state.value;
    final updated = CreditSettings(
      userId: userId,
      creditLimit: creditLimit,
      billDueDay: billDueDay,
      updatedAt: DateTime.now(),
    );
    state = AsyncData(updated);

    if (client != null && user != null) {
      try {
        await client
            .from('credit_settings')
            .upsert(updated.toJson(), onConflict: 'user_id');
        ref.read(notificationDebouncedSyncProvider)();
      } catch (e) {
        state = AsyncData(prev);
        AppLog.e('CreditSettingsNotifier.saveSettings error', e);
        rethrow;
      }
    }
  }
}

final creditSettingsProvider =
    AsyncNotifierProvider<CreditSettingsNotifier, CreditSettings?>(() {
      return CreditSettingsNotifier();
    });

/// Persists the last selected account ('debit' | 'credit') in SharedPreferences.
class LastAccountNotifier extends Notifier<String> {
  static const String prefKey = 'last_account';

  @override
  String build() {
    _load();
    return ExpenseAccount.debit;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(prefKey);
      if (saved == ExpenseAccount.credit || saved == ExpenseAccount.debit) {
        state = saved!;
      }
    } catch (_) {}
  }

  Future<void> setAccount(String account) async {
    final normalized = account == ExpenseAccount.credit
        ? ExpenseAccount.credit
        : ExpenseAccount.debit;
    state = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKey, normalized);
    } catch (_) {}
  }
}

final lastAccountProvider = NotifierProvider<LastAccountNotifier, String>(() {
  return LastAccountNotifier();
});

// =========================================================================
// 2. SAVINGS GOALS NOTIFIER & PROVIDER
// =========================================================================

class SavingsGoalsNotifier extends AsyncNotifier<List<SavingsGoal>> {
  SupabaseClient? get _supabase {
    try {
      if (Supabase.instance.isInitialized) {
        return Supabase.instance.client;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<List<SavingsGoal>> build() async {
    return _fetchOrCreateGoals();
  }

  Future<List<SavingsGoal>> _fetchOrCreateGoals() async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return [];

    try {
      final res = await client
          .from('savings_goals')
          .select()
          .eq('user_id', user.id)
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);

      final list = (res as List<dynamic>)
          .map((j) => SavingsGoal.fromJson(j as Map<String, dynamic>))
          .toList();

      // Check if General savings row exists, seed if missing
      final hasGeneral = list.any((g) => g.isGeneral);
      if (!hasGeneral) {
        final settings = ref.read(expenseSettingsProvider).value;
        final initialGeneral = SavingsGoal(
          id: _uuid.v4(),
          userId: user.id,
          name: 'General savings',
          targetAmount: null,
          savedAmount: settings?.totalSavings ?? 0.0,
          iconKey: 'savings',
          isGeneral: true,
          isFeatured: false,
          status: 'active',
          createdAt: DateTime.now(),
        );
        try {
          await client.from('savings_goals').insert(initialGeneral.toJson());
          list.add(initialGeneral);
        } catch (_) {}
      }

      // Ensure at least one goal is featured if any active non-general goal exists
      final hasFeatured = list.any((g) => g.isFeatured && g.status == 'active');
      if (!hasFeatured) {
        final firstActiveIndex = list.indexWhere(
          (g) => g.status == 'active' && !g.isGeneral,
        );
        if (firstActiveIndex != -1) {
          final featured = list[firstActiveIndex].copyWith(isFeatured: true);
          list[firstActiveIndex] = featured;
          try {
            await client
                .from('savings_goals')
                .update({'is_featured': true})
                .eq('id', featured.id);
          } catch (_) {}
        }
      }

      return list;
    } catch (e) {
      AppLog.e('SavingsGoalsNotifier._fetchOrCreateGoals error', e);
      return [];
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = AsyncData(await _fetchOrCreateGoals());
  }

  Future<SavingsGoal> createGoal({
    required String name,
    required double targetAmount,
    String? iconKey,
  }) async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    final currentGoals = state.value ?? [];

    final hasFeatured = currentGoals.any((g) => g.isFeatured && g.status == 'active');
    final isFeatured = !hasFeatured;

    final newGoal = SavingsGoal(
      id: _uuid.v4(),
      userId: user?.id ?? 'local_user',
      name: name.trim(),
      targetAmount: targetAmount,
      savedAmount: 0.0,
      iconKey: iconKey ?? 'savings',
      isGeneral: false,
      isFeatured: isFeatured,
      status: 'active',
      sortOrder: currentGoals.length,
      createdAt: DateTime.now(),
    );

    state = AsyncData([...currentGoals, newGoal]);

    if (client != null && user != null) {
      try {
        await client.from('savings_goals').insert(newGoal.toJson());
      } catch (e) {
        state = AsyncData(currentGoals);
        AppLog.e('createGoal error', e);
        rethrow;
      }
    }

    return newGoal;
  }

  Future<void> updateGoal(SavingsGoal goal) async {
    final client = _supabase;
    final currentGoals = state.value ?? [];
    final index = currentGoals.indexWhere((g) => g.id == goal.id);
    if (index == -1) return;

    final updated = [...currentGoals];
    updated[index] = goal;
    state = AsyncData(updated);

    if (client != null) {
      try {
        await client
            .from('savings_goals')
            .update({
              'name': goal.name,
              'target_amount': goal.targetAmount,
              'icon_key': goal.iconKey,
            })
            .eq('id', goal.id);
      } catch (e) {
        state = AsyncData(currentGoals);
        AppLog.e('updateGoal error', e);
        rethrow;
      }
    }
  }

  Future<void> setFeaturedGoal(String goalId) async {
    final client = _supabase;
    final currentGoals = state.value ?? [];

    final updated = currentGoals.map((g) {
      if (g.id == goalId) return g.copyWith(isFeatured: true);
      if (g.isFeatured) return g.copyWith(isFeatured: false);
      return g;
    }).toList();

    state = AsyncData(updated);

    if (client != null) {
      try {
        await client
            .from('savings_goals')
            .update({'is_featured': false})
            .eq('is_featured', true);
        await client
            .from('savings_goals')
            .update({'is_featured': true})
            .eq('id', goalId);
      } catch (e) {
        state = AsyncData(currentGoals);
        AppLog.e('setFeaturedGoal error', e);
        rethrow;
      }
    }
  }

  Future<void> addMoneyToGoal({
    required String goalId,
    required double amount,
    DateTime? txDate,
  }) async {
    final client = _supabase;
    final currentGoals = state.value ?? [];
    final goalIndex = currentGoals.indexWhere((g) => g.id == goalId);
    if (goalIndex == -1) return;

    final goal = currentGoals[goalIndex];
    final updatedGoal = goal.copyWith(savedAmount: goal.savedAmount + amount);
    final updatedList = [...currentGoals];
    updatedList[goalIndex] = updatedGoal;
    state = AsyncData(updatedList);

    // Also optimistically log transaction in ledger
    final newTx = ExpenseTransaction(
      id: _uuid.v4(),
      userId: goal.userId,
      title: 'To ${goal.name}',
      category: 'General',
      amount: amount,
      txType: 'goal_in',
      txDate: txDate ?? DateTime.now(),
      goalId: goalId,
    );
    ref.read(allTransactionsProvider.notifier).insertOptimistic(newTx);

    if (client != null) {
      try {
        await client.rpc('goal_add', params: {
          'goal_id': goalId,
          'amount': amount,
          'tx_date': (txDate ?? DateTime.now()).toIso8601String(),
        });
        await ref.read(allTransactionsProvider.notifier).refresh();
      } catch (e) {
        state = AsyncData(currentGoals);
        ref.read(allTransactionsProvider.notifier).removeOptimistic(newTx.id);
        AppLog.e('addMoneyToGoal error', e);
        rethrow;
      }
    }
  }

  Future<void> takeMoneyOutFromGoal({
    required String goalId,
    required double amount,
    DateTime? txDate,
  }) async {
    final client = _supabase;
    final currentGoals = state.value ?? [];
    final goalIndex = currentGoals.indexWhere((g) => g.id == goalId);
    if (goalIndex == -1) return;

    final goal = currentGoals[goalIndex];
    if (goal.savedAmount < amount) {
      throw ArgumentError('Cannot take out more than saved amount');
    }

    final updatedGoal = goal.copyWith(savedAmount: goal.savedAmount - amount);
    final updatedList = [...currentGoals];
    updatedList[goalIndex] = updatedGoal;
    state = AsyncData(updatedList);

    final newTx = ExpenseTransaction(
      id: _uuid.v4(),
      userId: goal.userId,
      title: 'From ${goal.name}',
      category: 'General',
      amount: amount,
      txType: 'goal_out',
      txDate: txDate ?? DateTime.now(),
      goalId: goalId,
    );
    ref.read(allTransactionsProvider.notifier).insertOptimistic(newTx);

    if (client != null) {
      try {
        await client.rpc('goal_take_out', params: {
          'goal_id': goalId,
          'amount': amount,
          'tx_date': (txDate ?? DateTime.now()).toIso8601String(),
        });
        await ref.read(allTransactionsProvider.notifier).refresh();
      } catch (e) {
        state = AsyncData(currentGoals);
        ref.read(allTransactionsProvider.notifier).removeOptimistic(newTx.id);
        AppLog.e('takeMoneyOutFromGoal error', e);
        rethrow;
      }
    }
  }

  Future<void> moveFromGeneralSavings({
    required String toGoalId,
    required double amount,
  }) async {
    final client = _supabase;
    final currentGoals = state.value ?? [];
    final generalIndex = currentGoals.indexWhere((g) => g.isGeneral);
    final toIndex = currentGoals.indexWhere((g) => g.id == toGoalId);
    if (generalIndex == -1 || toIndex == -1) return;

    final generalGoal = currentGoals[generalIndex];
    final toGoal = currentGoals[toIndex];
    if (generalGoal.savedAmount < amount) {
      throw ArgumentError('Insufficient General savings balance');
    }

    final updated = [...currentGoals];
    updated[generalIndex] =
        generalGoal.copyWith(savedAmount: generalGoal.savedAmount - amount);
    updated[toIndex] = toGoal.copyWith(savedAmount: toGoal.savedAmount + amount);
    state = AsyncData(updated);

    if (client != null) {
      try {
        await client.rpc('goal_move', params: {
          'from_goal_id': generalGoal.id,
          'to_goal_id': toGoalId,
          'amount': amount,
        });
      } catch (e) {
        state = AsyncData(currentGoals);
        AppLog.e('moveFromGeneralSavings error', e);
        rethrow;
      }
    }
  }

  Future<void> markGoalBought({
    required String goalId,
    DateTime? txDate,
  }) async {
    final client = _supabase;
    final currentGoals = state.value ?? [];
    final goalIndex = currentGoals.indexWhere((g) => g.id == goalId);
    if (goalIndex == -1) return;

    final goal = currentGoals[goalIndex];
    final date = txDate ?? DateTime.now();

    final updated = [...currentGoals];
    var nextFeaturedId = '';
    if (goal.isFeatured) {
      final nextActive = currentGoals.firstWhere(
        (g) => g.status == 'active' && !g.isGeneral && g.id != goalId,
        orElse: () => goal,
      );
      if (nextActive.id != goalId) {
        nextFeaturedId = nextActive.id;
      }
    }

    for (int i = 0; i < updated.length; i++) {
      if (updated[i].id == goalId) {
        updated[i] = updated[i].copyWith(
          status: 'achieved',
          achievedAt: date,
          isFeatured: false,
        );
      } else if (updated[i].id == nextFeaturedId) {
        updated[i] = updated[i].copyWith(isFeatured: true);
      }
    }
    state = AsyncData(updated);

    // Ledger neutral row: txType = 'goal_bought'
    final boughtTx = ExpenseTransaction(
      id: _uuid.v4(),
      userId: goal.userId,
      title: 'Bought: ${goal.name}',
      category: 'General',
      amount: goal.savedAmount,
      txType: 'goal_bought',
      txDate: date,
      goalId: goalId,
    );
    ref.read(allTransactionsProvider.notifier).insertOptimistic(boughtTx);

    if (client != null) {
      try {
        await client.rpc('goal_mark_bought', params: {
          'goal_id': goalId,
          'tx_date': date.toIso8601String(),
        });
        await ref.read(allTransactionsProvider.notifier).refresh();
      } catch (e) {
        state = AsyncData(currentGoals);
        ref.read(allTransactionsProvider.notifier).removeOptimistic(boughtTx.id);
        AppLog.e('markGoalBought error', e);
        rethrow;
      }
    }
  }

  Future<void> deleteGoal(String goalId) async {
    final client = _supabase;
    final currentGoals = state.value ?? [];
    final goalIndex = currentGoals.indexWhere((g) => g.id == goalId);
    if (goalIndex == -1) return;

    final goal = currentGoals[goalIndex];
    if (goal.isGeneral) {
      throw StateError('Cannot delete General savings goal');
    }

    final generalIndex = currentGoals.indexWhere((g) => g.isGeneral);
    final updated = <SavingsGoal>[];

    var nextFeaturedId = '';
    if (goal.isFeatured) {
      final nextActive = currentGoals.firstWhere(
        (g) => g.status == 'active' && !g.isGeneral && g.id != goalId,
        orElse: () => goal,
      );
      if (nextActive.id != goalId) {
        nextFeaturedId = nextActive.id;
      }
    }

    for (int i = 0; i < currentGoals.length; i++) {
      if (i == goalIndex) continue;
      var g = currentGoals[i];
      if (i == generalIndex) {
        g = g.copyWith(savedAmount: g.savedAmount + goal.savedAmount);
      }
      if (g.id == nextFeaturedId) {
        g = g.copyWith(isFeatured: true);
      }
      updated.add(g);
    }
    state = AsyncData(updated);

    if (client != null) {
      try {
        await client.rpc('goal_delete', params: {'goal_id': goalId});
      } catch (e) {
        state = AsyncData(currentGoals);
        AppLog.e('deleteGoal error', e);
        rethrow;
      }
    }
  }
}

final savingsGoalsProvider =
    AsyncNotifierProvider<SavingsGoalsNotifier, List<SavingsGoal>>(() {
      return SavingsGoalsNotifier();
    });

final featuredGoalProvider = Provider<SavingsGoal?>((ref) {
  final goals = ref.watch(savingsGoalsProvider).value ?? [];
  try {
    return goals.firstWhere((g) => g.isFeatured && g.status == 'active');
  } catch (_) {
    try {
      return goals.firstWhere((g) => g.status == 'active' && !g.isGeneral);
    } catch (_) {
      return null;
    }
  }
});

final generalSavingsGoalProvider = Provider<SavingsGoal?>((ref) {
  final goals = ref.watch(savingsGoalsProvider).value ?? [];
  try {
    return goals.firstWhere((g) => g.isGeneral);
  } catch (_) {
    return null;
  }
});

final activeGoalsProvider = Provider<List<SavingsGoal>>((ref) {
  final goals = ref.watch(savingsGoalsProvider).value ?? [];
  return goals.where((g) => g.status == 'active' && !g.isGeneral).toList();
});

final achievedGoalsProvider = Provider<List<SavingsGoal>>((ref) {
  final goals = ref.watch(savingsGoalsProvider).value ?? [];
  return goals.where((g) => g.status == 'achieved').toList();
});

// =========================================================================
// 3. TRANSACTIONS NOTIFIER & PROVIDER
// =========================================================================

class AllTransactionsNotifier extends AsyncNotifier<List<ExpenseTransaction>> {
  SupabaseClient? get _supabase {
    try {
      if (Supabase.instance.isInitialized) {
        return Supabase.instance.client;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<List<ExpenseTransaction>> build() async {
    return _fetchTransactions();
  }

  Future<List<ExpenseTransaction>> _fetchTransactions() async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return [];

    try {
      final res = await client
          .from('expense_transactions')
          .select()
          .eq('user_id', user.id)
          .order('tx_date', ascending: false);

      final list = res as List<dynamic>;
      return list
          .map((j) => ExpenseTransaction.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (e) {
      AppLog.e('AllTransactionsNotifier._fetchTransactions error', e);
      return [];
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = AsyncData(await _fetchTransactions());
  }

  void insertOptimistic(ExpenseTransaction tx) {
    final current = state.value ?? [];
    state = AsyncData([tx, ...current]);
  }

  void removeOptimistic(String txId) {
    final current = state.value ?? [];
    state = AsyncData(current.where((t) => t.id != txId).toList());
  }

  Future<ExpenseTransaction> logTransaction({
    required String title,
    required String category,
    required double amount,
    required String txType,
    String? goalId,
    DateTime? txDate,
  }) async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    final userId = user?.id ?? 'local_user';

    if (amount <= 0) {
      throw ArgumentError('Transaction amount must be strictly greater than 0');
    }

    final newTx = ExpenseTransaction(
      id: _uuid.v4(),
      userId: userId,
      title: title.trim(),
      category: category.trim(),
      amount: amount,
      txType: txType,
      account: txType == 'credit_payment'
          ? ExpenseAccount.credit
          : ExpenseAccount.debit,
      txDate: txDate ?? DateTime.now(),
      goalId: goalId,
    );

    final currentTxs = state.value ?? [];
    state = AsyncData([newTx, ...currentTxs]);

    if (client != null && user != null) {
      try {
        await client.from('expense_transactions').insert(newTx.toJson());

        if (txType == 'saved') {
          // Legacy support: update total_savings
          final currentSettings = ref.read(expenseSettingsProvider).value;
          if (currentSettings != null) {
            final newTotalSavings = currentSettings.totalSavings + amount;
            await client
                .from('expense_settings')
                .update({'total_savings': newTotalSavings})
                .eq('user_id', user.id);
            await ref.read(expenseSettingsProvider.notifier).refreshSettings();
          }
        }
        ref.read(notificationDebouncedSyncProvider)();
      } catch (e) {
        state = AsyncData(currentTxs);
        AppLog.e('logTransaction error', e);
        rethrow;
      }
    }

    return newTx;
  }

  /// Logs a transaction with an explicit [account] ('debit' | 'credit').
  /// Delegates to [logTransaction] for standard debit rows to preserve
  /// compatibility with test overrides.
  Future<ExpenseTransaction> logTransactionWithAccount({
    required String title,
    required String category,
    required double amount,
    required String txType,
    String account = ExpenseAccount.debit,
    String? goalId,
    DateTime? txDate,
  }) async {
    if (account == ExpenseAccount.debit && txType != 'credit_payment') {
      return logTransaction(
        title: title,
        category: category,
        amount: amount,
        txType: txType,
        goalId: goalId,
        txDate: txDate,
      );
    }

    final client = _supabase;
    final user = client?.auth.currentUser;
    final userId = user?.id ?? 'local_user';

    if (amount <= 0) {
      throw ArgumentError('Transaction amount must be strictly greater than 0');
    }

    final normalizedAccount = txType == 'credit_payment'
        ? ExpenseAccount.credit
        : account;

    final newTx = ExpenseTransaction(
      id: _uuid.v4(),
      userId: userId,
      title: title.trim(),
      category: category.trim(),
      amount: amount,
      txType: txType,
      account: normalizedAccount,
      txDate: txDate ?? DateTime.now(),
      goalId: goalId,
    );

    final currentTxs = state.value ?? [];
    state = AsyncData([newTx, ...currentTxs]);

    if (client != null && user != null) {
      try {
        await client.from('expense_transactions').insert(newTx.toJson());
        ref.read(notificationDebouncedSyncProvider)();
      } catch (e) {
        state = AsyncData(currentTxs);
        AppLog.e('logTransactionWithAccount error', e);
        rethrow;
      }
    }

    return newTx;
  }

  Future<void> deleteTransaction(ExpenseTransaction tx) async {
    final client = _supabase;
    final user = client?.auth.currentUser;

    final currentTxs = state.value ?? [];
    final updatedTxs = currentTxs.where((t) => t.id != tx.id).toList();
    state = AsyncData(updatedTxs);

    try {
      if (tx.txType == 'saved') {
        await ref
            .read(expenseSettingsProvider.notifier)
            .adjustSavings(-tx.amount);
      } else if (tx.txType == 'goal_in' && tx.goalId != null) {
        // Deduct from goal
        final goals = ref.read(savingsGoalsProvider).value ?? [];
        final g = goals.firstWhere((item) => item.id == tx.goalId, orElse: () => goals.first);
        await ref.read(savingsGoalsProvider.notifier).updateGoal(
              g.copyWith(savedAmount: max(0.0, g.savedAmount - tx.amount)),
            );
      } else if (tx.txType == 'goal_out' && tx.goalId != null) {
        // Add back to goal
        final goals = ref.read(savingsGoalsProvider).value ?? [];
        final g = goals.firstWhere((item) => item.id == tx.goalId, orElse: () => goals.first);
        await ref.read(savingsGoalsProvider.notifier).updateGoal(
              g.copyWith(savedAmount: g.savedAmount + tx.amount),
            );
      }

      if (client != null && user != null) {
        if (tx.goalId != null) {
          await client.rpc('goal_reverse_transaction', params: {'p_tx_id': tx.id});
        } else {
          await client.from('expense_transactions').delete().eq('id', tx.id);
        }
      }
      ref.read(notificationDebouncedSyncProvider)();
    } catch (e) {
      state = AsyncData(currentTxs);
      AppLog.e('deleteTransaction error', e);
      rethrow;
    }
  }

  Future<void> restoreTransaction(ExpenseTransaction tx) async {
    final client = _supabase;
    final user = client?.auth.currentUser;

    final currentTxs = state.value ?? [];
    final updatedTxs = [tx, ...currentTxs.where((t) => t.id != tx.id)]
      ..sort((a, b) => b.txDate.compareTo(a.txDate));
    state = AsyncData(updatedTxs);

    try {
      if (tx.txType == 'saved') {
        await ref
            .read(expenseSettingsProvider.notifier)
            .adjustSavings(tx.amount);
      } else if (tx.txType == 'goal_in' && tx.goalId != null) {
        final goals = ref.read(savingsGoalsProvider).value ?? [];
        final g = goals.firstWhere((item) => item.id == tx.goalId, orElse: () => goals.first);
        await ref.read(savingsGoalsProvider.notifier).updateGoal(
              g.copyWith(savedAmount: g.savedAmount + tx.amount),
            );
      } else if (tx.txType == 'goal_out' && tx.goalId != null) {
        final goals = ref.read(savingsGoalsProvider).value ?? [];
        final g = goals.firstWhere((item) => item.id == tx.goalId, orElse: () => goals.first);
        await ref.read(savingsGoalsProvider.notifier).updateGoal(
              g.copyWith(savedAmount: max(0.0, g.savedAmount - tx.amount)),
            );
      }

      if (client != null && user != null) {
        await client.from('expense_transactions').insert(tx.toJson());
      }
      ref.read(notificationDebouncedSyncProvider)();
    } catch (e) {
      AppLog.e('restoreTransaction error', e);
    }
  }

  Future<void> coverDeficitFromSavings(double amount) async {
    final currentSettings = ref.read(expenseSettingsProvider).value;
    if (currentSettings == null || amount <= 0) return;
    final coverAmount = min(amount, currentSettings.totalSavings);
    if (coverAmount <= 0) return;

    await logTransaction(
      title: 'Transfer from Savings Locker',
      category: 'General',
      amount: coverAmount,
      txType: 'received',
    );

    await ref
        .read(expenseSettingsProvider.notifier)
        .adjustSavings(-coverAmount);
  }
}

final allTransactionsProvider =
    AsyncNotifierProvider<AllTransactionsNotifier, List<ExpenseTransaction>>(
      () {
        return AllTransactionsNotifier();
      },
    );

// =========================================================================
// 4. MONTH SUMMARIES NOTIFIER & PROVIDER
// =========================================================================

class MonthSummariesNotifier extends AsyncNotifier<List<ExpenseMonthSummary>> {
  SupabaseClient? get _supabase {
    try {
      if (Supabase.instance.isInitialized) {
        return Supabase.instance.client;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<List<ExpenseMonthSummary>> build() async {
    return _fetchSummaries();
  }

  Future<List<ExpenseMonthSummary>> _fetchSummaries() async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return [];

    try {
      final res = await client
          .from('expense_month_summaries')
          .select()
          .eq('user_id', user.id)
          .order('month', ascending: false);

      final list = res as List<dynamic>;
      return list
          .map((j) => ExpenseMonthSummary.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (e) {
      AppLog.e('MonthSummariesNotifier._fetchSummaries error', e);
      return [];
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = AsyncData(await _fetchSummaries());
  }
}

final monthSummariesProvider =
    AsyncNotifierProvider<MonthSummariesNotifier, List<ExpenseMonthSummary>>(
      () {
        return MonthSummariesNotifier();
      },
    );

// =========================================================================
// 5. MONTH SELECTION & NAVIGATION PROVIDERS
// =========================================================================

class SelectedMonthKeyNotifier extends Notifier<String> {
  @override
  String build() {
    return AppDateUtils.monthKey(DateTime.now());
  }

  void select(String monthKey) => state = monthKey;

  void selectPrevious(List<String> availableMonths) {
    final index = availableMonths.indexOf(state);
    if (index > 0) {
      state = availableMonths[index - 1];
    }
  }

  void selectNext(List<String> availableMonths) {
    final index = availableMonths.indexOf(state);
    if (index >= 0 && index < availableMonths.length - 1) {
      state = availableMonths[index + 1];
    }
  }
}

final selectedMonthKeyProvider =
    NotifierProvider<SelectedMonthKeyNotifier, String>(() {
      return SelectedMonthKeyNotifier();
    });

final availableMonthKeysProvider = Provider<List<String>>((ref) {
  final currentMonth = AppDateUtils.monthKey(DateTime.now());
  final monthsSet = <String>{currentMonth};

  final settings = ref.watch(expenseSettingsProvider).value;
  if (settings != null && settings.lastResetMonth.isNotEmpty) {
    monthsSet.add(settings.lastResetMonth);
  }

  final summaries = ref.watch(monthSummariesProvider).value ?? [];
  for (final s in summaries) {
    monthsSet.add(s.month);
  }

  final transactions = ref.watch(allTransactionsProvider).value ?? [];
  for (final t in transactions) {
    monthsSet.add(AppDateUtils.monthKey(t.txDate));
  }

  final sortedList = monthsSet.toList()..sort();
  final earliestMonth = sortedList.first;

  String cursor = earliestMonth;
  final continuousSet = <String>{};
  while (!AppDateUtils.isMonthBefore(currentMonth, cursor)) {
    continuousSet.add(cursor);
    cursor = AppDateUtils.nextMonthKey(cursor);
  }
  continuousSet.add(currentMonth);

  return continuousSet.toList()..sort();
});

final isCurrentMonthSelectedProvider = Provider<bool>((ref) {
  final selected = ref.watch(selectedMonthKeyProvider);
  final current = AppDateUtils.monthKey(DateTime.now());
  return selected == current;
});

final transactionsForSelectedMonthProvider = Provider<List<ExpenseTransaction>>(
  (ref) {
    final selectedMonth = ref.watch(selectedMonthKeyProvider);
    final allTxs = ref.watch(allTransactionsProvider).value ?? [];
    return allTxs
        .where((t) => AppDateUtils.monthKey(t.txDate) == selectedMonth)
        .toList();
  },
);

final summaryForSelectedMonthProvider = Provider<ExpenseMonthSummary?>((ref) {
  final selectedMonth = ref.watch(selectedMonthKeyProvider);
  final summaries = ref.watch(monthSummariesProvider).value ?? [];
  try {
    return summaries.firstWhere((s) => s.month == selectedMonth);
  } catch (_) {
    return null;
  }
});

// =========================================================================
// 6. CURRENT MONTH CASH FLOW & METRIC PROVIDERS
// =========================================================================

final previousMonthKeyProvider = Provider<String>((ref) {
  final currentMonth = AppDateUtils.monthKey(DateTime.now());
  return AppDateUtils.prevMonthKey(currentMonth);
});

final previousMonthSummaryProvider = Provider<ExpenseMonthSummary?>((ref) {
  final prevMonth = ref.watch(previousMonthKeyProvider);
  final summaries = ref.watch(monthSummariesProvider).value ?? [];
  try {
    return summaries.firstWhere((s) => s.month == prevMonth);
  } catch (_) {
    return null;
  }
});

final previousMonthDeficitProvider = Provider<double>((ref) {
  final prevSummary = ref.watch(previousMonthSummaryProvider);
  if (prevSummary != null && prevSummary.remainder < 0) {
    return -prevSummary.remainder;
  }
  return 0.0;
});

final effectiveMonthlyAllowanceProvider = Provider<double>((ref) {
  final settings = ref.watch(expenseSettingsProvider).value;
  final baseAllowance = settings?.monthlyAllowance ?? 0.0;
  final deficit = ref.watch(previousMonthDeficitProvider);
  return baseAllowance - deficit;
});

final currentMonthTransactionsProvider = Provider<List<ExpenseTransaction>>((
  ref,
) {
  final currentMonth = AppDateUtils.monthKey(DateTime.now());
  final allTxs = ref.watch(allTransactionsProvider).value ?? [];
  return allTxs
      .where((t) => AppDateUtils.monthKey(t.txDate) == currentMonth)
      .toList();
});

final currentMonthSpentDebitProvider = Provider<double>((ref) {
  final txs = ref.watch(currentMonthTransactionsProvider);
  return txs
      .where((t) => t.txType == 'spent' && t.isDebit)
      .fold<double>(0.0, (sum, t) => sum + t.amount);
});

final currentMonthCreditTakenProvider = Provider<double>((ref) {
  final txs = ref.watch(currentMonthTransactionsProvider);
  return txs
      .where((t) => t.isCreditPurchase)
      .fold<double>(0.0, (sum, t) => sum + t.amount);
});

final currentMonthCreditRepaidProvider = Provider<double>((ref) {
  final txs = ref.watch(currentMonthTransactionsProvider);
  return txs
      .where((t) => t.isCreditPayment)
      .fold<double>(0.0, (sum, t) => sum + t.amount);
});

/// Total Debit wallet outflow for the current month:
/// spentDebit + creditRepaid (bill payments leave the Debit wallet).
/// Credit purchases are NOT included in Debit outflow.
final currentMonthSpentProvider = Provider<double>((ref) {
  final spentDebit = ref.watch(currentMonthSpentDebitProvider);
  final creditRepaid = ref.watch(currentMonthCreditRepaidProvider);
  return spentDebit + creditRepaid;
});

/// Live credit accounting snapshot for the current calendar month.
final currentMonthCreditStatsProvider = Provider<CreditMonthStats>((ref) {
  final allTxs = ref.watch(allTransactionsProvider).value ?? [];
  final currentMonth = AppDateUtils.monthKey(DateTime.now());
  return CreditMath.computeMonthStats(allTxs, currentMonth);
});

/// Live credit accounting snapshot for the selected month in ledger/deck.
final selectedMonthCreditStatsProvider = Provider<CreditMonthStats>((ref) {
  final allTxs = ref.watch(allTransactionsProvider).value ?? [];
  final selectedMonth = ref.watch(selectedMonthKeyProvider);
  return CreditMath.computeMonthStats(allTxs, selectedMonth);
});

/// Total credit outstanding across all history (what must be repaid right now).
final totalCreditOutstandingProvider = Provider<double>((ref) {
  final allTxs = ref.watch(allTransactionsProvider).value ?? [];
  return CreditMath.computeTotalOutstanding(allTxs);
});

final currentMonthReceivedProvider = Provider<double>((ref) {
  final txs = ref.watch(currentMonthTransactionsProvider);
  return txs
      .where((t) => t.txType == 'received' || t.txType == 'goal_out')
      .fold<double>(0.0, (sum, t) => sum + t.amount);
});

final currentMonthSavedProvider = Provider<double>((ref) {
  final txs = ref.watch(currentMonthTransactionsProvider);
  return txs
      .where((t) => t.txType == 'saved' || t.txType == 'goal_in')
      .fold<double>(0.0, (sum, t) => sum + t.amount);
});

final currentMonthToGoalsProvider = Provider<double>((ref) {
  final txs = ref.watch(currentMonthTransactionsProvider);
  return txs
      .where((t) => t.txType == 'goal_in')
      .fold<double>(0.0, (sum, t) => sum + t.amount);
});

final currentMonthTotalPoolProvider = Provider<double>((ref) {
  final effectiveAllowance = ref.watch(effectiveMonthlyAllowanceProvider);
  final received = ref.watch(currentMonthReceivedProvider);
  return effectiveAllowance + received;
});

final currentMonthRemainingBalanceProvider = Provider<double>((ref) {
  final totalPool = ref.watch(currentMonthTotalPoolProvider);
  final spent = ref.watch(currentMonthSpentProvider);
  final saved = ref.watch(currentMonthSavedProvider);
  return totalPool - (spent + saved);
});

final currentMonthDaysRemainingProvider = Provider<int>((ref) {
  final now = DateTime.now();
  final lastDay = DateTime(now.year, now.month + 1, 0).day;
  return max(1, lastDay - now.day + 1);
});

final currentMonthDailySafeSpendProvider = Provider<double>((ref) {
  final remaining = ref.watch(currentMonthRemainingBalanceProvider);
  final daysLeft = ref.watch(currentMonthDaysRemainingProvider);
  if (remaining <= 0) return 0.0;
  return remaining / daysLeft;
});

// =========================================================================
// 7. TODAY SPEND & SAFE LIMIT PROVIDERS (Card 2: Today)
// =========================================================================

class TodayLimitInfo {
  final double spentToday;
  final double dailyLimit;
  final double leftToday;
  final int daysLeft;

  const TodayLimitInfo({
    required this.spentToday,
    required this.dailyLimit,
    required this.leftToday,
    required this.daysLeft,
  });

  bool get isOverLimit => spentToday > dailyLimit;
  double get progress => dailyLimit > 0 ? (spentToday / dailyLimit) : 0.0;
  double get remainingToday => max(0.0, leftToday);
}

final todayTransactionsProvider = todayItemsProvider;

final todaySpentProvider = Provider<double>((ref) {
  final allTxs = ref.watch(allTransactionsProvider).value ?? [];
  final now = DateTime.now();
  return allTxs.where((t) {
    final isDebitOutflow = (t.txType == 'spent' && t.isDebit) || t.isCreditPayment;
    if (!isDebitOutflow) return false;
    final loc = t.txDate.toLocal();
    return loc.year == now.year && loc.month == now.month && loc.day == now.day;
  }).fold<double>(0.0, (sum, t) => sum + t.amount);
});

final todayItemsProvider = Provider<List<ExpenseTransaction>>((ref) {
  final allTxs = ref.watch(allTransactionsProvider).value ?? [];
  final now = DateTime.now();
  return allTxs.where((t) {
    final isDebitOutflow = (t.txType == 'spent' && t.isDebit) || t.isCreditPayment;
    if (!isDebitOutflow) return false;
    final loc = t.txDate.toLocal();
    return loc.year == now.year && loc.month == now.month && loc.day == now.day;
  }).toList();
});

final todayCreditPurchasesProvider = Provider<List<ExpenseTransaction>>((ref) {
  final allTxs = ref.watch(allTransactionsProvider).value ?? [];
  final now = DateTime.now();
  return allTxs.where((t) {
    if (!t.isCreditPurchase) return false;
    final loc = t.txDate.toLocal();
    return loc.year == now.year && loc.month == now.month && loc.day == now.day;
  }).toList();
});

final todayLimitInfoProvider = Provider<TodayLimitInfo>((ref) {
  final now = DateTime.now();
  final lastDay = DateTime(now.year, now.month + 1, 0).day;
  final daysLeft = max(1, lastDay - now.day + 1);

  final remaining = ref.watch(currentMonthRemainingBalanceProvider);
  final spentToday = ref.watch(todaySpentProvider);

  final dailyLimit = max(0.0, remaining + spentToday) / daysLeft;
  final leftToday = dailyLimit - spentToday;

  return TodayLimitInfo(
    spentToday: spentToday,
    dailyLimit: dailyLimit,
    leftToday: leftToday,
    daysLeft: daysLeft,
  );
});

// =========================================================================
// 8. CATEGORY SPEND BREAKDOWN PROVIDER (Card 3: Categories)
// =========================================================================

enum CategoryPeriod {
  month,
  week,
}

class CategoryPeriodNotifier extends Notifier<CategoryPeriod> {
  @override
  CategoryPeriod build() => CategoryPeriod.month;

  void setPeriod(CategoryPeriod p) => state = p;
}

final categoryPeriodProvider =
    NotifierProvider<CategoryPeriodNotifier, CategoryPeriod>(
  CategoryPeriodNotifier.new,
);

class CategoryItemBreakdown {
  final String category;
  final double amount;
  final double percentage; // 0..100
  final int itemCount;

  const CategoryItemBreakdown({
    required this.category,
    required this.amount,
    required this.percentage,
    this.itemCount = 0,
  });
}

class CategorySpendBreakdown {
  final List<CategoryItemBreakdown> items;
  final double totalSpent;
  final String? topCategory;
  final double topCategoryPercentage;
  final LedgerAccountFilter accountFilter;

  const CategorySpendBreakdown({
    required this.items,
    required this.totalSpent,
    this.topCategory,
    this.topCategoryPercentage = 0.0,
    this.accountFilter = LedgerAccountFilter.all,
  });
}

final categorySpendBreakdownProvider = Provider<CategorySpendBreakdown>((ref) {
  final period = ref.watch(categoryPeriodProvider);
  final accountFilter = ref.watch(ledgerAccountFilterProvider);
  final List<ExpenseTransaction> relevantTxs;

  bool matchesAccount(ExpenseTransaction t) {
    switch (accountFilter) {
      case LedgerAccountFilter.all:
        return true;
      case LedgerAccountFilter.debit:
        return t.isDebit;
      case LedgerAccountFilter.credit:
        return t.isCredit;
    }
  }

  if (period == CategoryPeriod.week) {
    final allTxs = ref.watch(allTransactionsProvider).value ?? [];
    final now = DateTime.now();
    // Monday of the current week (weekday 1 is Monday in Dart)
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    relevantTxs = allTxs.where((t) {
      if (t.txType != 'spent' || !matchesAccount(t)) return false;
      final localDate = AppDateUtils.dateOnly(t.txDate.toLocal());
      return !localDate.isBefore(monday) && !t.txDate.isAfter(now);
    }).toList();
  } else {
    final selectedTxs = ref.watch(transactionsForSelectedMonthProvider);
    relevantTxs = selectedTxs
        .where((t) => t.txType == 'spent' && matchesAccount(t))
        .toList();
  }

  final totalSpent =
      relevantTxs.fold<double>(0.0, (sum, t) => sum + t.amount);

  final categoryOrder = [
    ExpenseCategories.food,
    ExpenseCategories.travel,
    ExpenseCategories.collegeStudy,
    ExpenseCategories.gymDiet,
    ExpenseCategories.personal,
    ExpenseCategories.general,
  ];

  final Map<String, double> categorySums = {};
  final Map<String, int> categoryCounts = {};
  for (final cat in categoryOrder) {
    categorySums[cat] = 0.0;
    categoryCounts[cat] = 0;
  }
  for (final tx in relevantTxs) {
    categorySums[tx.category] =
        (categorySums[tx.category] ?? 0.0) + tx.amount;
    categoryCounts[tx.category] =
        (categoryCounts[tx.category] ?? 0) + 1;
  }

  String? topCat;
  double topAmount = -1.0;
  for (final entry in categorySums.entries) {
    if (entry.value > topAmount && entry.value > 0) {
      topAmount = entry.value;
      topCat = entry.key;
    }
  }

  final items = categoryOrder.map((cat) {
    final amt = categorySums[cat] ?? 0.0;
    final count = categoryCounts[cat] ?? 0;
    final pct = totalSpent > 0 ? (amt / totalSpent * 100.0) : 0.0;
    return CategoryItemBreakdown(
      category: cat,
      amount: amt,
      percentage: pct,
      itemCount: count,
    );
  }).toList();

  final topPercentage = totalSpent > 0 && topAmount > 0
      ? (topAmount / totalSpent * 100.0)
      : 0.0;

  return CategorySpendBreakdown(
    items: items,
    totalSpent: totalSpent,
    topCategory: topCat,
    topCategoryPercentage: topPercentage,
    accountFilter: accountFilter,
  );
});

// =========================================================================
// 9. RECENT ITEMS & FILTER PROVIDERS
// =========================================================================

final recentSpentItemsProvider = Provider<List<RecentExpenseItem>>((ref) {
  final allTxs = ref.watch(allTransactionsProvider).value ?? [];
  return RecentItemsHelper.computeRecentItems(allTxs);
});

class WalletDeckIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setIndex(int index) => state = index;
}

final walletDeckIndexProvider =
    NotifierProvider<WalletDeckIndexNotifier, int>(() {
  return WalletDeckIndexNotifier();
});

class LedgerCategoryFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setCategory(String? cat) => state = cat;
  void setFilter(String cat) => state = cat;
  void clearFilter() => state = null;
}

final ledgerCategoryFilterProvider =
    NotifierProvider<LedgerCategoryFilterNotifier, String?>(() {
  return LedgerCategoryFilterNotifier();
});

class LedgerFilterNotifier extends Notifier<String> {
  @override
  String build() => 'all';

  void setFilter(String filter) {
    state = state == filter ? 'all' : filter;
  }

  void clear() => state = 'all';
}

enum LedgerAccountFilter {
  all,
  debit,
  credit;

  String get label {
    switch (this) {
      case LedgerAccountFilter.all:
        return 'All';
      case LedgerAccountFilter.debit:
        return 'Debit';
      case LedgerAccountFilter.credit:
        return 'Credit';
    }
  }
}

class LedgerAccountFilterNotifier extends Notifier<LedgerAccountFilter> {
  @override
  LedgerAccountFilter build() => LedgerAccountFilter.all;

  void setFilter(LedgerAccountFilter filter) => state = filter;
  void reset() => state = LedgerAccountFilter.all;
}

final ledgerAccountFilterProvider =
    NotifierProvider<LedgerAccountFilterNotifier, LedgerAccountFilter>(() {
  return LedgerAccountFilterNotifier();
});

final ledgerFilterProvider =
    NotifierProvider<LedgerFilterNotifier, String>(() {
  return LedgerFilterNotifier();
});

final filteredTransactionsForSelectedMonthProvider =
    Provider<List<ExpenseTransaction>>((ref) {
  final txs = ref.watch(transactionsForSelectedMonthProvider);
  final accountFilter = ref.watch(ledgerAccountFilterProvider);
  final typeFilter = ref.watch(ledgerFilterProvider);
  final catFilter = ref.watch(ledgerCategoryFilterProvider);

  var result = txs;
  if (accountFilter == LedgerAccountFilter.debit) {
    result = result.where((t) => t.isDebit).toList();
  } else if (accountFilter == LedgerAccountFilter.credit) {
    result = result.where((t) => t.isCredit || t.isCreditPayment).toList();
  }
  if (typeFilter != 'all') {
    result = result.where((t) => t.txType == typeFilter).toList();
  }
  if (catFilter != null && catFilter.isNotEmpty) {
    result = result.where((t) => t.category == catFilter).toList();
  }
  return result;
});
