import '../../models/expense_transaction.dart';

class RecentExpenseItem {
  final String title;
  final String category;
  final double lastAmount;
  final DateTime lastLoggedAt;
  final int count;

  const RecentExpenseItem({
    required this.title,
    required this.category,
    required this.lastAmount,
    required this.lastLoggedAt,
    required this.count,
  });
}

class RecentItemsHelper {
  RecentItemsHelper._();

  /// Computes up to 5 most-logged spent items over the last 90 days.
  /// Ranks by frequency descending, tie-breaks by recency.
  /// If fewer than 5 repeat items exist, fills with the most recent distinct items.
  static List<RecentExpenseItem> computeRecentItems(
    List<ExpenseTransaction> transactions, [
    DateTime? relativeNow,
  ]) {
    final now = relativeNow ?? DateTime.now();
    final cutoff = now.subtract(const Duration(days: 90));

    final spentTxs = transactions.where((tx) {
      return tx.txType == 'spent' && tx.title.trim().isNotEmpty;
    }).toList();

    if (spentTxs.isEmpty) return const [];

    // Filter by last 90 days if any exist, otherwise fallback to all spent txs
    var scoped = spentTxs.where((tx) => tx.txDate.isAfter(cutoff)).toList();
    if (scoped.isEmpty) {
      scoped = spentTxs;
    }

    // Group by lowercase normalized title
    final Map<String, List<ExpenseTransaction>> grouped = {};
    for (final tx in scoped) {
      final key = tx.title.trim().toLowerCase();
      grouped.putIfAbsent(key, () => []).add(tx);
    }

    final items = <RecentExpenseItem>[];
    for (final entry in grouped.entries) {
      final txs = entry.value;
      // Sort newest first
      txs.sort((a, b) => b.txDate.compareTo(a.txDate));
      final newest = txs.first;
      items.add(
        RecentExpenseItem(
          title: newest.title.trim(),
          category: newest.category,
          lastAmount: newest.amount,
          lastLoggedAt: newest.txDate,
          count: txs.length,
        ),
      );
    }

    // Separate into repeats (> 1) and non-repeats (== 1)
    final repeats = items.where((it) => it.count > 1).toList()
      ..sort((a, b) {
        final cmp = b.count.compareTo(a.count);
        if (cmp != 0) return cmp;
        return b.lastLoggedAt.compareTo(a.lastLoggedAt);
      });

    final singles = items.where((it) => it.count == 1).toList()
      ..sort((a, b) => b.lastLoggedAt.compareTo(a.lastLoggedAt));

    final result = <RecentExpenseItem>[...repeats];
    for (final s in singles) {
      if (result.length >= 5) break;
      result.add(s);
    }

    return result.take(5).toList();
  }
}
