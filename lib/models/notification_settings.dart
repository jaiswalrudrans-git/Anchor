import 'dart:convert';
import 'package:flutter/material.dart';

/// Complete application notification configuration (V2).
class NotificationSettings {
  // Tasks & Daily Plan
  final bool timedTaskRemindersEnabled;
  final bool rolloverAlertEnabled;
  final bool morningPlanEnabled;
  final String morningTime; // default "08:00"
  final bool eveningNudgeEnabled;
  final String eveningTime; // default "20:00"

  // Academics (fixed times: exams 8 PM day before + 8 AM morning of; assignments 8 PM day before)
  final bool examRemindersEnabled;
  final bool assignmentRemindersEnabled;
  final bool overdueAssignmentNudge; // default false

  // Habits
  final bool habitRemindersEnabled;

  // Expenses
  final bool expenseReminderEnabled;
  final String expenseReminderTime; // default "21:00"
  final bool weeklySummaryEnabled;
  final int weeklySummaryWeekday; // 1 = Mon .. 7 = Sun (default 7)
  final String weeklySummaryTime; // default "20:00"
  final bool creditBillReminderEnabled; // default false

  // General
  final bool dismissedBatteryTip;
  final bool exactAlarmHintShown;

  const NotificationSettings({
    this.timedTaskRemindersEnabled = true,
    this.rolloverAlertEnabled = true,
    this.morningPlanEnabled = true,
    this.morningTime = '08:00',
    this.eveningNudgeEnabled = true,
    this.eveningTime = '20:00',
    this.examRemindersEnabled = true,
    this.assignmentRemindersEnabled = true,
    this.overdueAssignmentNudge = false,
    this.habitRemindersEnabled = true,
    this.expenseReminderEnabled = true,
    this.expenseReminderTime = '21:00',
    this.weeklySummaryEnabled = true,
    this.weeklySummaryWeekday = DateTime.sunday,
    this.weeklySummaryTime = '20:00',
    this.creditBillReminderEnabled = false,
    this.dismissedBatteryTip = false,
    this.exactAlarmHintShown = false,
  });

  TimeOfDay get morningTimeOfDay => parseTime(morningTime, 8, 0);
  TimeOfDay get eveningTimeOfDay => parseTime(eveningTime, 20, 0);
  TimeOfDay get expenseTimeOfDay => parseTime(expenseReminderTime, 21, 0);
  TimeOfDay get weeklySummaryTimeOfDay => parseTime(weeklySummaryTime, 20, 0);

  static TimeOfDay parseTime(String time, int fallbackH, int fallbackM) {
    final parts = time.split(':');
    final h = int.tryParse(parts.first) ?? fallbackH;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? fallbackM) : fallbackM;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  NotificationSettings copyWith({
    bool? timedTaskRemindersEnabled,
    bool? rolloverAlertEnabled,
    bool? morningPlanEnabled,
    String? morningTime,
    bool? eveningNudgeEnabled,
    String? eveningTime,
    bool? examRemindersEnabled,
    bool? assignmentRemindersEnabled,
    bool? overdueAssignmentNudge,
    bool? habitRemindersEnabled,
    bool? expenseReminderEnabled,
    String? expenseReminderTime,
    bool? weeklySummaryEnabled,
    int? weeklySummaryWeekday,
    String? weeklySummaryTime,
    bool? creditBillReminderEnabled,
    bool? dismissedBatteryTip,
    bool? exactAlarmHintShown,
  }) {
    return NotificationSettings(
      timedTaskRemindersEnabled:
          timedTaskRemindersEnabled ?? this.timedTaskRemindersEnabled,
      rolloverAlertEnabled: rolloverAlertEnabled ?? this.rolloverAlertEnabled,
      morningPlanEnabled: morningPlanEnabled ?? this.morningPlanEnabled,
      morningTime: morningTime ?? this.morningTime,
      eveningNudgeEnabled: eveningNudgeEnabled ?? this.eveningNudgeEnabled,
      eveningTime: eveningTime ?? this.eveningTime,
      examRemindersEnabled: examRemindersEnabled ?? this.examRemindersEnabled,
      assignmentRemindersEnabled:
          assignmentRemindersEnabled ?? this.assignmentRemindersEnabled,
      overdueAssignmentNudge:
          overdueAssignmentNudge ?? this.overdueAssignmentNudge,
      habitRemindersEnabled:
          habitRemindersEnabled ?? this.habitRemindersEnabled,
      expenseReminderEnabled:
          expenseReminderEnabled ?? this.expenseReminderEnabled,
      expenseReminderTime: expenseReminderTime ?? this.expenseReminderTime,
      weeklySummaryEnabled: weeklySummaryEnabled ?? this.weeklySummaryEnabled,
      weeklySummaryWeekday: weeklySummaryWeekday ?? this.weeklySummaryWeekday,
      weeklySummaryTime: weeklySummaryTime ?? this.weeklySummaryTime,
      creditBillReminderEnabled:
          creditBillReminderEnabled ?? this.creditBillReminderEnabled,
      dismissedBatteryTip: dismissedBatteryTip ?? this.dismissedBatteryTip,
      exactAlarmHintShown: exactAlarmHintShown ?? this.exactAlarmHintShown,
    );
  }

  Map<String, dynamic> toJson() => {
        'timed_task_reminders_enabled': timedTaskRemindersEnabled,
        'rollover_alert_enabled': rolloverAlertEnabled,
        'morning_plan_enabled': morningPlanEnabled,
        'morning_time': morningTime,
        'evening_nudge_enabled': eveningNudgeEnabled,
        'evening_time': eveningTime,
        'exam_reminders_enabled': examRemindersEnabled,
        'assignment_reminders_enabled': assignmentRemindersEnabled,
        'overdue_assignment_nudge': overdueAssignmentNudge,
        'habit_reminders_enabled': habitRemindersEnabled,
        'expense_reminder_enabled': expenseReminderEnabled,
        'expense_reminder_time': expenseReminderTime,
        'weekly_summary_enabled': weeklySummaryEnabled,
        'weekly_summary_weekday': weeklySummaryWeekday,
        'weekly_summary_time': weeklySummaryTime,
        'credit_bill_reminder_enabled': creditBillReminderEnabled,
        'dismissed_battery_tip': dismissedBatteryTip,
        'exact_alarm_hint_shown': exactAlarmHintShown,
      };

  factory NotificationSettings.fromJson(Map<String, dynamic> json) {
    return NotificationSettings(
      timedTaskRemindersEnabled:
          json['timed_task_reminders_enabled'] as bool? ?? true,
      rolloverAlertEnabled: json['rollover_alert_enabled'] as bool? ?? true,
      morningPlanEnabled: json['morning_plan_enabled'] as bool? ?? true,
      morningTime: json['morning_time'] as String? ?? '08:00',
      eveningNudgeEnabled: json['evening_nudge_enabled'] as bool? ?? true,
      eveningTime: json['evening_time'] as String? ?? '20:00',
      examRemindersEnabled: json['exam_reminders_enabled'] as bool? ?? true,
      assignmentRemindersEnabled:
          json['assignment_reminders_enabled'] as bool? ?? true,
      overdueAssignmentNudge:
          json['overdue_assignment_nudge'] as bool? ?? false,
      habitRemindersEnabled: json['habit_reminders_enabled'] as bool? ?? true,
      expenseReminderEnabled:
          json['expense_reminder_enabled'] as bool? ?? true,
      expenseReminderTime: json['expense_reminder_time'] as String? ?? '21:00',
      weeklySummaryEnabled: json['weekly_summary_enabled'] as bool? ?? true,
      weeklySummaryWeekday:
          (json['weekly_summary_weekday'] as num?)?.toInt().clamp(1, 7) ??
              DateTime.sunday,
      weeklySummaryTime: json['weekly_summary_time'] as String? ?? '20:00',
      creditBillReminderEnabled:
          json['credit_bill_reminder_enabled'] as bool? ?? false,
      dismissedBatteryTip: json['dismissed_battery_tip'] as bool? ?? false,
      exactAlarmHintShown: json['exact_alarm_hint_shown'] as bool? ?? false,
    );
  }

  String serialize() => jsonEncode(toJson());

  static NotificationSettings deserialize(String? raw) {
    if (raw == null || raw.isEmpty) return const NotificationSettings();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return NotificationSettings.fromJson(map);
    } catch (_) {
      return const NotificationSettings();
    }
  }
}
