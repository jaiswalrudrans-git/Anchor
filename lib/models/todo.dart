import 'package:flutter/material.dart';

import '../core/utils/date_utils.dart';

@immutable
class Todo {
  final String id;
  final String userId;
  final String title;
  final DateTime scheduledDate;
  final bool isCompleted;
  final int rolloverCount;
  final DateTime createdAt;
  final String? remindTime; // "HH:mm" 24h format, nullable

  const Todo({
    required this.id,
    required this.userId,
    required this.title,
    required this.scheduledDate,
    required this.isCompleted,
    this.rolloverCount = 0,
    required this.createdAt,
    this.remindTime,
  });

  TimeOfDay? get remindTimeOfDay {
    if (remindTime == null || remindTime!.isEmpty) return null;
    final parts = remindTime!.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  static String? normalizeDbTime(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty) return null;
    final parts = s.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  Todo copyWith({
    String? id,
    String? userId,
    String? title,
    DateTime? scheduledDate,
    bool? isCompleted,
    int? rolloverCount,
    DateTime? createdAt,
    String? remindTime,
    bool clearRemindTime = false,
  }) {
    return Todo(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      isCompleted: isCompleted ?? this.isCompleted,
      rolloverCount: rolloverCount ?? this.rolloverCount,
      createdAt: createdAt ?? this.createdAt,
      remindTime: clearRemindTime ? null : (remindTime ?? this.remindTime),
    );
  }

  factory Todo.fromJson(Map<String, dynamic> json) {
    return Todo(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      scheduledDate: AppDateUtils.parseDbDate(json['scheduled_date'] as String),
      isCompleted: json['is_completed'] as bool? ?? false,
      rolloverCount: (json['rollover_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      remindTime: normalizeDbTime(json['remind_time']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'scheduled_date': AppDateUtils.formatDbDate(scheduledDate),
      'is_completed': isCompleted,
      'rollover_count': rolloverCount,
      'created_at': createdAt.toIso8601String(),
      'remind_time': remindTime,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Todo &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          title == other.title &&
          scheduledDate == other.scheduledDate &&
          isCompleted == other.isCompleted &&
          rolloverCount == other.rolloverCount &&
          createdAt == other.createdAt &&
          remindTime == other.remindTime;

  @override
  int get hashCode =>
      id.hashCode ^
      userId.hashCode ^
      title.hashCode ^
      scheduledDate.hashCode ^
      isCompleted.hashCode ^
      rolloverCount.hashCode ^
      createdAt.hashCode ^
      remindTime.hashCode;
}
