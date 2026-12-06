import 'dart:math' as math;

import '../../models/expense_transaction.dart';
import 'date_utils.dart';

/// Utilization severity tones for credit card limit bar.
/// - accent: < 70%
/// - caution: 70% to < 90%
/// - danger: >= 90%
enum CreditUtilizationTone { accent, caution, danger }

/// Pure snapshot of credit account metrics for a given calendar month.
class CreditMonthStats {
  final String monthKey;
  final double carriedIn;
  final double creditTaken;
  final double creditRepaid;
  final double outstanding;

  const CreditMonthStats({
    required this.monthKey,
    required this.carriedIn,
    required this.creditTaken,
    required this.creditRepaid,
    required this.outstanding,
  });

  bool get isPaidAhead => outstanding < -0.005;
  bool get isAllClear => outstanding.abs() <= 0.005;
  bool get hasActivity =>
      carriedIn.abs() > 0.005 ||
      creditTaken > 0 ||
      creditRepaid > 0 ||
      outstanding.abs() > 0.005;

  /// Total credit balance that existed to cover in this month.
  double get totalToCover => math.max(0.0, carriedIn) + creditTaken;

  /// Repaid fraction of [totalToCover] clamped to 0..1.
  double get repaidRatio {
    final denom = totalToCover;
    if (denom <= 0) {
      return (creditRepaid > 0 || isPaidAhead) ? 1.0 : 0.0;
    }
    if (outstanding <= 0) return 1.0;
    return ((denom - outstanding) / denom).clamp(0.0, 1.0);
  }
}

/// Pure helper functions for Credit account accounting, due dates, and utilization.
class CreditMath {
  CreditMath._();

  /// Computes [CreditMonthStats] for [monthKey] using date-only month boundaries
  /// from [transactions] as the single source of truth.
  static CreditMonthStats computeMonthStats(
    List<ExpenseTransaction> transactions,
    String monthKey,
  ) {
    double preTaken = 0.0;
    double preRepaid = 0.0;
    double monthTaken = 0.0;
    double monthRepaid = 0.0;

    for (final tx in transactions) {
      final txMonth = AppDateUtils.monthKey(tx.txDate.toLocal());
      if (txMonth == monthKey) {
        if (tx.isCreditPurchase) {
          monthTaken += tx.amount;
        } else if (tx.isCreditPayment) {
          monthRepaid += tx.amount;
        }
      } else if (AppDateUtils.isMonthBefore(txMonth, monthKey)) {
        if (tx.isCreditPurchase) {
          preTaken += tx.amount;
        } else if (tx.isCreditPayment) {
          preRepaid += tx.amount;
        }
      }
    }

    final carriedIn = preTaken - preRepaid;
    final outstanding = carriedIn + monthTaken - monthRepaid;

    return CreditMonthStats(
      monthKey: monthKey,
      carriedIn: carriedIn,
      creditTaken: monthTaken,
      creditRepaid: monthRepaid,
      outstanding: outstanding,
    );
  }

  /// Computes total current credit outstanding across all transactions up to end of all history.
  static double computeTotalOutstanding(List<ExpenseTransaction> transactions) {
    double taken = 0.0;
    double repaid = 0.0;
    for (final tx in transactions) {
      if (tx.isCreditPurchase) {
        taken += tx.amount;
      } else if (tx.isCreditPayment) {
        repaid += tx.amount;
      }
    }
    return taken - repaid;
  }

  /// Returns true if deleting [tx] would make total outstanding negative
  /// (later/existing repayments exceed remaining purchases), returning the paid-ahead amount.
  static double? paidAheadIfDeleted(
    List<ExpenseTransaction> transactions,
    ExpenseTransaction tx,
  ) {
    if (!tx.isCreditPurchase) return null;
    final currentTotal = computeTotalOutstanding(transactions);
    final afterDelete = currentTotal - tx.amount;
    if (afterDelete < -0.005) {
      return -afterDelete;
    }
    return null;
  }

  /// Resolves the actual due date in `(year, month)` for a bill due day `1..31`.
  /// In short months (e.g. Feb with due day 31), clamps to the last day of that month.
  static DateTime dueDateForMonth(int year, int month, int billDueDay) {
    final lastDay = DateTime(year, month + 1, 0).day;
    final clampedDay = billDueDay.clamp(1, lastDay);
    return DateTime(year, month, clampedDay);
  }

  /// Resolves the next upcoming due date relative to [relativeTo] (date-only).
  static DateTime nextDueDate(int billDueDay, [DateTime? relativeTo]) {
    final now = relativeTo ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final thisMonthDue = dueDateForMonth(today.year, today.month, billDueDay);
    if (!thisMonthDue.isBefore(today)) {
      return thisMonthDue;
    }
    final nextMonth = today.month == 12
        ? DateTime(today.year + 1, 1, 1)
        : DateTime(today.year, today.month + 1, 1);
    return dueDateForMonth(nextMonth.year, nextMonth.month, billDueDay);
  }

  /// Returns whole days until the next due date (0 = Due today).
  static int daysUntilDue(int billDueDay, [DateTime? relativeTo]) {
    final now = relativeTo ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = nextDueDate(billDueDay, today);
    return due.difference(today).inDays;
  }

  /// Computes utilization ratio (0..infinity) = outstanding / limit.
  static double utilizationRatio(double outstanding, double? creditLimit) {
    if (creditLimit == null || creditLimit <= 0 || outstanding <= 0) return 0.0;
    return outstanding / creditLimit;
  }

  /// Computes utilization tone:
  /// - `< 70%`: accent
  /// - `70% .. < 90%`: caution
  /// - `>= 90%`: danger
  static CreditUtilizationTone utilizationTone(
    double outstanding,
    double? creditLimit,
  ) {
    final ratio = utilizationRatio(outstanding, creditLimit);
    if (ratio >= 0.90) return CreditUtilizationTone.danger;
    if (ratio >= 0.70) return CreditUtilizationTone.caution;
    return CreditUtilizationTone.accent;
  }
}
