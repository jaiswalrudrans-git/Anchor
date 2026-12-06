import 'package:flutter/foundation.dart';

import 'model_helpers.dart';

@immutable
class SavingsGoal {
  final String id;
  final String userId;
  final String name;
  final double? targetAmount;
  final double savedAmount;
  final String? iconKey;
  final bool isGeneral;
  final bool isFeatured;
  final String status; // 'active' | 'achieved'
  final DateTime? achievedAt;
  final int sortOrder;
  final DateTime createdAt;

  const SavingsGoal({
    required this.id,
    required this.userId,
    required this.name,
    this.targetAmount,
    this.savedAmount = 0.0,
    this.iconKey,
    this.isGeneral = false,
    this.isFeatured = false,
    this.status = 'active',
    this.achievedAt,
    this.sortOrder = 0,
    required this.createdAt,
  });

  bool get isAchieved => status == 'achieved';
  bool get isTargetReached =>
      targetAmount != null && targetAmount! > 0 && savedAmount >= targetAmount!;

  double get progress {
    if (targetAmount == null || targetAmount! <= 0) return 0.0;
    return (savedAmount / targetAmount!).clamp(0.0, 1.0);
  }

  SavingsGoal copyWith({
    String? id,
    String? userId,
    String? name,
    double? targetAmount,
    double? savedAmount,
    String? iconKey,
    bool? isGeneral,
    bool? isFeatured,
    String? status,
    DateTime? achievedAt,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    return SavingsGoal(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      iconKey: iconKey ?? this.iconKey,
      isGeneral: isGeneral ?? this.isGeneral,
      isFeatured: isFeatured ?? this.isFeatured,
      status: status ?? this.status,
      achievedAt: achievedAt ?? this.achievedAt,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory SavingsGoal.fromJson(Map<String, dynamic> json) {
    return SavingsGoal(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      name: json['name'] as String,
      targetAmount: json['target_amount'] != null
          ? parseDouble(json['target_amount'], 0.0)
          : null,
      savedAmount: parseDouble(json['saved_amount'], 0.0),
      iconKey: json['icon_key'] as String?,
      isGeneral: json['is_general'] as bool? ?? false,
      isFeatured: json['is_featured'] as bool? ?? false,
      status: (json['status'] as String?) ?? 'active',
      achievedAt: json['achieved_at'] != null
          ? DateTime.parse(json['achieved_at'] as String)
          : null,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      if (targetAmount != null) 'target_amount': targetAmount,
      'saved_amount': savedAmount,
      if (iconKey != null) 'icon_key': iconKey,
      'is_general': isGeneral,
      'is_featured': isFeatured,
      'status': status,
      if (achievedAt != null) 'achieved_at': achievedAt!.toIso8601String(),
      'sort_order': sortOrder,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavingsGoal &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          name == other.name &&
          targetAmount == other.targetAmount &&
          savedAmount == other.savedAmount &&
          iconKey == other.iconKey &&
          isGeneral == other.isGeneral &&
          isFeatured == other.isFeatured &&
          status == other.status &&
          achievedAt == other.achievedAt &&
          sortOrder == other.sortOrder &&
          createdAt == other.createdAt;

  @override
  int get hashCode =>
      id.hashCode ^
      userId.hashCode ^
      name.hashCode ^
      targetAmount.hashCode ^
      savedAmount.hashCode ^
      iconKey.hashCode ^
      isGeneral.hashCode ^
      isFeatured.hashCode ^
      status.hashCode ^
      achievedAt.hashCode ^
      sortOrder.hashCode ^
      createdAt.hashCode;
}
