import 'package:flutter/foundation.dart';

import 'model_helpers.dart';

@immutable
class CreditSettings {
  final String userId;
  final double? creditLimit;
  final int? billDueDay; // 1..31
  final DateTime updatedAt;

  const CreditSettings({
    required this.userId,
    this.creditLimit,
    this.billDueDay,
    required this.updatedAt,
  });

  bool get hasLimit => creditLimit != null && creditLimit! > 0;
  bool get hasDueDay => billDueDay != null && billDueDay! >= 1 && billDueDay! <= 31;

  CreditSettings copyWith({
    String? userId,
    double? creditLimit,
    bool clearCreditLimit = false,
    int? billDueDay,
    bool clearBillDueDay = false,
    DateTime? updatedAt,
  }) {
    return CreditSettings(
      userId: userId ?? this.userId,
      creditLimit: clearCreditLimit ? null : (creditLimit ?? this.creditLimit),
      billDueDay: clearBillDueDay ? null : (billDueDay ?? this.billDueDay),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory CreditSettings.fromJson(Map<String, dynamic> json) {
    final rawLimit = json['credit_limit'];
    final rawDueDay = json['bill_due_day'];
    return CreditSettings(
      userId: json['user_id'] as String,
      creditLimit: rawLimit == null ? null : parseDouble(rawLimit, 0.0),
      billDueDay: rawDueDay == null ? null : (rawDueDay as num).toInt(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'credit_limit': creditLimit,
      'bill_due_day': billDueDay,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CreditSettings &&
          runtimeType == other.runtimeType &&
          userId == other.userId &&
          creditLimit == other.creditLimit &&
          billDueDay == other.billDueDay &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode =>
      userId.hashCode ^
      creditLimit.hashCode ^
      billDueDay.hashCode ^
      updatedAt.hashCode;
}
