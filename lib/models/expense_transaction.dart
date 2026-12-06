import 'package:flutter/foundation.dart';

import 'model_helpers.dart';

/// Account types supported by Anchor Expenses.
abstract final class ExpenseAccount {
  static const String debit = 'debit';
  static const String credit = 'credit';
}

@immutable
class ExpenseTransaction {
  final String id;
  final String userId;
  final String title;
  final String category;
  final double amount;
  // 'spent' | 'received' | 'saved' | 'goal_in' | 'goal_out' | 'goal_bought' | 'credit_payment'
  final String txType;
  final String account; // 'debit' | 'credit'
  final DateTime txDate;
  final String? goalId;

  const ExpenseTransaction({
    required this.id,
    required this.userId,
    required this.title,
    required this.category,
    required this.amount,
    required this.txType,
    this.account = ExpenseAccount.debit,
    required this.txDate,
    this.goalId,
  });

  bool get isCredit => account == ExpenseAccount.credit;
  bool get isDebit => account != ExpenseAccount.credit;
  bool get isCreditPurchase => isCredit && txType == 'spent';
  bool get isCreditPayment => txType == 'credit_payment';

  bool get isGoalRow =>
      txType == 'goal_in' || txType == 'goal_out' || txType == 'goal_bought';

  ExpenseTransaction copyWith({
    String? id,
    String? userId,
    String? title,
    String? category,
    double? amount,
    String? txType,
    String? account,
    DateTime? txDate,
    String? goalId,
  }) {
    return ExpenseTransaction(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      txType: txType ?? this.txType,
      account: account ?? this.account,
      txDate: txDate ?? this.txDate,
      goalId: goalId ?? this.goalId,
    );
  }

  factory ExpenseTransaction.fromJson(Map<String, dynamic> json) {
    final txType = json['tx_type'] as String;
    final rawAccount = json['account'] as String?;
    final account = rawAccount ??
        (txType == 'credit_payment'
            ? ExpenseAccount.credit
            : ExpenseAccount.debit);
    return ExpenseTransaction(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      category: json['category'] as String,
      amount: parseDouble(json['amount'], 0.0),
      txType: txType,
      account: account,
      txDate: DateTime.parse(json['tx_date'] as String),
      goalId: json['goal_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'category': category,
      'amount': amount,
      'tx_type': txType,
      'account': account,
      'tx_date': txDate.toIso8601String(),
      if (goalId != null) 'goal_id': goalId,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseTransaction &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          title == other.title &&
          category == other.category &&
          amount == other.amount &&
          txType == other.txType &&
          account == other.account &&
          txDate == other.txDate &&
          goalId == other.goalId;

  @override
  int get hashCode =>
      id.hashCode ^
      userId.hashCode ^
      title.hashCode ^
      category.hashCode ^
      amount.hashCode ^
      txType.hashCode ^
      account.hashCode ^
      txDate.hashCode ^
      goalId.hashCode;
}
