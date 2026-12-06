import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

@immutable
class Habit {
  final String id;
  final String userId;
  final String title;
  final String icon;
  final DateTime createdAt;
  final int daysPerWeek;
  final List<int>? scheduledDays; // 1 = Monday, 7 = Sunday
  final bool reminderEnabled;
  final String? reminderTime; // "HH:mm" 24h format
  final int reminderRepeatCount; // 1 = once, 2..6 = evenly spaced
  final String? reminderUntil; // "HH:mm" 24h format

  String get name => title;

  const Habit({
    required this.id,
    required this.userId,
    required this.title,
    this.icon = 'check_circle',
    required this.createdAt,
    this.daysPerWeek = 7,
    this.scheduledDays,
    this.reminderEnabled = false,
    this.reminderTime,
    this.reminderRepeatCount = 1,
    this.reminderUntil,
  });

  TimeOfDay get effectiveReminderTime {
    return _parseTime(reminderTime) ?? const TimeOfDay(hour: 20, minute: 0);
  }

  TimeOfDay? get reminderUntilTime => _parseTime(reminderUntil);

  static TimeOfDay? _parseTime(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split(':');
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

  bool isScheduledForWeekday(int weekday) {
    if (scheduledDays != null && scheduledDays!.isNotEmpty) {
      return scheduledDays!.contains(weekday);
    }
    return true;
  }

  bool isScheduledOnDate(DateTime date) {
    return isScheduledForWeekday(date.weekday);
  }

  String get goalSummary {
    if (scheduledDays != null && scheduledDays!.isNotEmpty) {
      final days = List<int>.from(scheduledDays!)..sort();
      if (days.length == 7) {
        return 'Every day';
      }
      if (listEquals(days, [1, 2, 3, 4, 5])) {
        return 'Mon to Fri';
      }
      if (listEquals(days, [6, 7])) {
        return 'Weekends';
      }
      const dayNames = {
        1: 'Mon',
        2: 'Tue',
        3: 'Wed',
        4: 'Thu',
        5: 'Fri',
        6: 'Sat',
        7: 'Sun',
      };
      if (days.length <= 4) {
        return days.map((d) => dayNames[d] ?? '').join(', ');
      }
      return '${days.length} days a week';
    }
    if (daysPerWeek < 7) {
      return '$daysPerWeek days a week';
    }
    return 'Every day';
  }

  Habit copyWith({
    String? id,
    String? userId,
    String? title,
    String? icon,
    DateTime? createdAt,
    int? daysPerWeek,
    List<int>? scheduledDays,
    bool? reminderEnabled,
    String? reminderTime,
    bool clearReminderTime = false,
    int? reminderRepeatCount,
    String? reminderUntil,
    bool clearReminderUntil = false,
  }) {
    return Habit(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      icon: icon ?? this.icon,
      createdAt: createdAt ?? this.createdAt,
      daysPerWeek: daysPerWeek ?? this.daysPerWeek,
      scheduledDays: scheduledDays ?? this.scheduledDays,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderTime: clearReminderTime
          ? null
          : (reminderTime ?? this.reminderTime),
      reminderRepeatCount: reminderRepeatCount ?? this.reminderRepeatCount,
      reminderUntil: clearReminderUntil
          ? null
          : (reminderUntil ?? this.reminderUntil),
    );
  }

  factory Habit.fromJson(Map<String, dynamic> json) {
    List<int>? scheduled;
    if (json['scheduled_days'] != null) {
      scheduled = (json['scheduled_days'] as List)
          .map((e) => (e as num).toInt())
          .toList();
    }

    return Habit(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      icon: json['icon'] as String? ?? 'check_circle',
      createdAt: DateTime.parse(json['created_at'] as String),
      daysPerWeek: json['days_per_week'] as int? ?? 7,
      scheduledDays: scheduled,
      reminderEnabled: json['reminder_enabled'] as bool? ?? false,
      reminderTime: normalizeDbTime(json['reminder_time']),
      reminderRepeatCount:
          (json['reminder_repeat_count'] as num?)?.toInt().clamp(1, 6) ?? 1,
      reminderUntil: normalizeDbTime(json['reminder_until']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'icon': icon,
      'created_at': createdAt.toIso8601String(),
      'days_per_week': daysPerWeek,
      if (scheduledDays != null) 'scheduled_days': scheduledDays,
      'reminder_enabled': reminderEnabled,
      'reminder_time': reminderTime,
      'reminder_repeat_count': reminderRepeatCount,
      'reminder_until': reminderUntil,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Habit &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          title == other.title &&
          icon == other.icon &&
          createdAt == other.createdAt &&
          daysPerWeek == other.daysPerWeek &&
          listEquals(scheduledDays, other.scheduledDays) &&
          reminderEnabled == other.reminderEnabled &&
          reminderTime == other.reminderTime &&
          reminderRepeatCount == other.reminderRepeatCount &&
          reminderUntil == other.reminderUntil;

  @override
  int get hashCode =>
      id.hashCode ^
      userId.hashCode ^
      title.hashCode ^
      icon.hashCode ^
      createdAt.hashCode ^
      daysPerWeek.hashCode ^
      (scheduledDays?.length ?? 0).hashCode ^
      reminderEnabled.hashCode ^
      reminderTime.hashCode ^
      reminderRepeatCount.hashCode ^
      reminderUntil.hashCode;
}
