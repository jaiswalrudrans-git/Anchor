import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../models/expense_month_summary.dart';
import '../../models/expense_settings.dart';
import '../../models/expense_transaction.dart';
import '../utils/app_log.dart';
import '../utils/credit_math.dart';
import '../utils/date_utils.dart';

const _uuid = Uuid();

/// Pure data structure representing the calculation of a closed month.
@immutable
class MonthClose {
  final double allowance;
  final double received;
  final double spent;
  final double saved;
  final double remainder;
  final double carriedToSavings;

  const MonthClose({
    required this.allowance,
    required this.received,
    required this.spent,
    required this.saved,
    required this.remainder,
    required this.carriedToSavings,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthClose &&
          runtimeType == other.runtimeType &&
          allowance == other.allowance &&
          received == other.received &&
          spent == other.spent &&
          saved == other.saved &&
          remainder == other.remainder &&
          carriedToSavings == other.carriedToSavings;

  @override
  int get hashCode =>
      allowance.hashCode ^
      received.hashCode ^
      spent.hashCode ^
      saved.hashCode ^
      remainder.hashCode ^
      carriedToSavings.hashCode;
}

/// Service managing the monthly allowance ledger rollover,
/// closing past months, computing savings transfers, and saving historical snapshots.
class ExpenseResetService {
  final SupabaseClient? client;
  bool _isRunning = false;

  ExpenseResetService({this.client});

  SupabaseClient? get _supabase {
    if (client != null) return client;
    try {
      if (Supabase.instance.isInitialized) {
        return Supabase.instance.client;
      }
    } catch (_) {}
    return null;
  }

  // =========================================================================
  // PURE UTILITY FUNCTIONS (Directly unit testable without Supabase)
  // =========================================================================

  /// Pure computation for closing a month:
  /// - remainder = (allowance + received) - (spent + saved)
  /// - carried_to_savings = max(remainder, 0)
  /// Note: 'saved' transactions were ALREADY transferred to total_savings when logged,
  /// so they reduce the remaining balance and are not double-added.
  static MonthClose computeMonthClose({
    required double allowance,
    required double received,
    required double spent,
    required double saved,
  }) {
    final remainder = (allowance + received) - (spent + saved);
    final carriedToSavings = remainder > 0 ? remainder : 0.0;
    return MonthClose(
      allowance: allowance,
      received: received,
      spent: spent,
      saved: saved,
      remainder: remainder,
      carriedToSavings: carriedToSavings,
    );
  }

  /// Pure calculation of remaining balance for the active month:
  /// (allowance + received) - (spent + saved)
  static double computeRemainingBalance({
    required double allowance,
    required double received,
    required double spent,
    required double saved,
  }) {
    return (allowance + received) - (spent + saved);
  }

  // =========================================================================
  // MONTHLY ROLLOVER ENGINE
  // =========================================================================

  /// Executes monthly rollover logic:
  /// 1. Auto-seeds default expense_settings if missing.
  /// 2. If current month > last_reset_month, iterates month by month through all closed months.
  /// 3. Computes sums, remainder, and carried_to_savings for each closed month.
  /// 4. Upserts snapshot into expense_month_summaries.
  /// 5. In a single update, updates last_reset_month = currentMonth and accumulates total_savings.
  Future<void> runMonthlyReset() async {
    if (_isRunning) return;
    _isRunning = true;

    try {
      final client = _supabase;
      final user = client?.auth.currentUser;
      if (client == null || user == null) return;

      final now = DateTime.now();
      final currentMonth = AppDateUtils.monthKey(now);

      // 1. Fetch current expense_settings
      final settingsRes = await client
          .from('expense_settings')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (settingsRes == null) {
        // First app open for this user: insert default settings starting in current month
        final defaultSettings = ExpenseSettings(
          userId: user.id,
          monthlyAllowance: 0.0,
          totalSavings: 0.0,
          lastResetMonth: currentMonth,
        );
        await client.from('expense_settings').insert(defaultSettings.toJson());
        return;
      }

      final settings = ExpenseSettings.fromJson(settingsRes);
      final lastResetMonth = settings.lastResetMonth;

      // 2. If already up to date, nothing to close
      if (!AppDateUtils.isMonthBefore(lastResetMonth, currentMonth)) {
        return;
      }

      // 3. Multi-month loop: from lastResetMonth up to (excluding) currentMonth
      String iteratingMonth = lastResetMonth;
      double accumulatedSavings = 0.0;
      double carriedDeficit = 0.0;

      // Check if previous month before lastResetMonth had a negative remainder (deficit)
      final prevToReset = AppDateUtils.prevMonthKey(lastResetMonth);
      try {
        final prevSummaryRes = await client
            .from('expense_month_summaries')
            .select('remainder')
            .eq('user_id', user.id)
            .eq('month', prevToReset)
            .maybeSingle();
        if (prevSummaryRes != null) {
          final rem = (prevSummaryRes['remainder'] as num?)?.toDouble() ?? 0.0;
          if (rem < 0) {
            carriedDeficit = -rem;
          }
        }
      } catch (_) {}

        // Fetch all transactions up to end of last closed month for accurate
        // credit carry-in as well as iteratingMonth debit/credit totals.
        final allTxRes = await client
            .from('expense_transactions')
            .select()
            .eq('user_id', user.id);

        final allTxs = (allTxRes as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(ExpenseTransaction.fromJson)
            .toList();

        while (AppDateUtils.isMonthBefore(iteratingMonth, currentMonth)) {
          final monthTxs = allTxs.where(
            (t) => AppDateUtils.monthKey(t.txDate.toLocal()) == iteratingMonth,
          );

          // Debit wallet outflow = spentDebit + creditRepaid
          double spentDebitSum = 0.0;
          double creditRepaidSum = 0.0;
          double receivedSum = 0.0;
          double savedSum = 0.0;

          for (final tx in monthTxs) {
            if (tx.txType == 'spent' && tx.isDebit) {
              spentDebitSum += tx.amount;
            } else if (tx.isCreditPayment) {
              creditRepaidSum += tx.amount;
            } else if (tx.txType == 'received') {
              receivedSum += tx.amount;
            } else if (tx.txType == 'saved') {
              savedSum += tx.amount;
            }
          }

          final debitOutflow = spentDebitSum + creditRepaidSum;
          final effectiveAllowance = settings.monthlyAllowance - carriedDeficit;

          final close = computeMonthClose(
            allowance: effectiveAllowance,
            received: receivedSum,
            spent: debitOutflow,
            saved: savedSum,
          );

          if (close.remainder < 0) {
            carriedDeficit = -close.remainder;
          } else {
            carriedDeficit = 0.0;
          }

          // Compute credit stats snapshot for the closing month
          final creditStats = CreditMath.computeMonthStats(
            allTxs,
            iteratingMonth,
          );

          // Upsert idempotent snapshot for this closed month
          final summary = ExpenseMonthSummary(
            id: _uuid.v4(),
            userId: user.id,
            month: iteratingMonth,
            allowance: close.allowance,
            received: close.received,
            spent: close.spent,
            saved: close.saved,
            remainder: close.remainder,
            carriedToSavings: close.carriedToSavings,
            creditTaken: creditStats.creditTaken,
            creditRepaid: creditStats.creditRepaid,
            creditOwedEnd: creditStats.outstanding,
            closedAt: DateTime.now(),
          );

          await client
              .from('expense_month_summaries')
              .upsert(summary.toJson(), onConflict: 'user_id,month');

          accumulatedSavings += close.carriedToSavings;
          iteratingMonth = AppDateUtils.nextMonthKey(iteratingMonth);
        }

      // 4. Update last_reset_month and total_savings in a SINGLE atomic operation
      final newTotalSavings = settings.totalSavings + accumulatedSavings;
      await client
          .from('expense_settings')
          .update({
            'total_savings': newTotalSavings,
            'last_reset_month': currentMonth,
          })
          .eq('user_id', user.id);
    } catch (e) {
      AppLog.e('ExpenseResetService.runMonthlyReset error', e);
    } finally {
      _isRunning = false;
    }
  }
}

/// Riverpod provider for [ExpenseResetService].
final expenseResetServiceProvider = Provider<ExpenseResetService>((ref) {
  return ExpenseResetService();
});
