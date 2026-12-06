import 'dart:convert';
import 'package:flutter/foundation.dart';

/// Schema version for Anchor Android home screen widgets.
const int kWidgetSnapshotSchema = 1;

/// Task row in Today's Tasks widget.
@immutable
class WidgetTaskItem {
  final String id;
  final String title;
  final bool done;

  const WidgetTaskItem({
    required this.id,
    required this.title,
    required this.done,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'done': done,
      };

  factory WidgetTaskItem.fromJson(Map<String, dynamic> json) {
    return WidgetTaskItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      done: json['done'] as bool? ?? false,
    );
  }
}

/// Upcoming exam or assignment deadline for Academic Radar.
@immutable
class WidgetAcademicItem {
  final String id;
  final String title;
  final String subject;
  final String date; // ISO yyyy-MM-dd
  final String itemType; // 'assignment' | 'exam'
  final bool isCompleted;

  const WidgetAcademicItem({
    required this.id,
    required this.title,
    required this.subject,
    required this.date,
    required this.itemType,
    this.isCompleted = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subject': subject,
        'date': date,
        'item_type': itemType,
        'is_completed': isCompleted,
      };

  factory WidgetAcademicItem.fromJson(Map<String, dynamic> json) {
    return WidgetAcademicItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subject: json['subject'] as String? ?? '',
      date: json['date'] as String? ?? '',
      itemType: json['item_type'] as String? ?? 'assignment',
      isCompleted: json['is_completed'] as bool? ?? false,
    );
  }
}

/// Expense widget financial data.
@immutable
class WidgetExpenseData {
  final double allowance;
  final double spent;
  final double remaining;
  final String currencySymbol;
  final bool hasAllowance;

  const WidgetExpenseData({
    required this.allowance,
    required this.spent,
    required this.remaining,
    required this.currencySymbol,
    required this.hasAllowance,
  });

  Map<String, dynamic> toJson() => {
        'allowance': allowance,
        'spent': spent,
        'remaining': remaining,
        'currency_symbol': currencySymbol,
        'has_allowance': hasAllowance,
      };

  factory WidgetExpenseData.fromJson(Map<String, dynamic> json) {
    return WidgetExpenseData(
      allowance: (json['allowance'] as num?)?.toDouble() ?? 0.0,
      spent: (json['spent'] as num?)?.toDouble() ?? 0.0,
      remaining: (json['remaining'] as num?)?.toDouble() ?? 0.0,
      currencySymbol: json['currency_symbol'] as String? ?? '₹',
      hasAllowance: json['has_allowance'] as bool? ?? false,
    );
  }

  factory WidgetExpenseData.empty() {
    return const WidgetExpenseData(
      allowance: 0.0,
      spent: 0.0,
      remaining: 0.0,
      currencySymbol: '₹',
      hasAllowance: false,
    );
  }
}

/// Habit chip data.
@immutable
class WidgetHabitItem {
  final String id;
  final String name;
  final String iconKey;
  final bool doneToday;
  final int streak;
  final List<bool> past7Days;

  const WidgetHabitItem({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.doneToday,
    required this.streak,
    this.past7Days = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon_key': iconKey,
        'done_today': doneToday,
        'streak': streak,
        'past_7_days': past7Days,
      };

  factory WidgetHabitItem.fromJson(Map<String, dynamic> json) {
    final raw7Days = json['past_7_days'] as List<dynamic>?;
    final past7Days = raw7Days?.map((e) => e == true).toList() ?? const [];

    return WidgetHabitItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      iconKey: json['icon_key'] as String? ?? 'check_circle',
      doneToday: json['done_today'] as bool? ?? false,
      streak: (json['streak'] as num?)?.toInt() ?? 0,
      past7Days: past7Days,
    );
  }
}

/// Theme accent hex colors exported from AppPalette.
@immutable
class WidgetThemeData {
  final String accentLight;
  final String accentDark;
  final String onAccentLight;
  final String onAccentDark;
  final String accentSoftLight;
  final String accentSoftDark;

  const WidgetThemeData({
    required this.accentLight,
    required this.accentDark,
    required this.onAccentLight,
    required this.onAccentDark,
    required this.accentSoftLight,
    required this.accentSoftDark,
  });

  Map<String, dynamic> toJson() => {
        'accent_light': accentLight,
        'accent_dark': accentDark,
        'on_accent_light': onAccentLight,
        'on_accent_dark': onAccentDark,
        'accent_soft_light': accentSoftLight,
        'accent_soft_dark': accentSoftDark,
      };

  factory WidgetThemeData.fromJson(Map<String, dynamic> json) {
    return WidgetThemeData(
      accentLight: json['accent_light'] as String? ?? '#7556E8',
      accentDark: json['accent_dark'] as String? ?? '#A68BFF',
      onAccentLight: json['on_accent_light'] as String? ?? '#FFFFFF',
      onAccentDark: json['on_accent_dark'] as String? ?? '#111111',
      accentSoftLight: json['accent_soft_light'] as String? ?? '#ECE7FC',
      accentSoftDark: json['accent_soft_dark'] as String? ?? '#2B2245',
    );
  }

  factory WidgetThemeData.fallback() {
    return const WidgetThemeData(
      accentLight: '#7556E8',
      accentDark: '#A68BFF',
      onAccentLight: '#FFFFFF',
      onAccentDark: '#111111',
      accentSoftLight: '#ECE7FC',
      accentSoftDark: '#2B2245',
    );
  }
}

/// Complete snapshot stored in SharedPreferences for native Android widgets.
@immutable
class WidgetSnapshot {
  final int schema;
  final bool signedIn;
  final String updatedAt;
  final List<WidgetTaskItem> tasksToday;
  final int tasksTotal;
  final int tasksDone;
  final bool killIdleUnlocked;
  final int killIdleRemaining;
  final List<WidgetAcademicItem> exams;
  final List<WidgetAcademicItem> assignments;
  final WidgetExpenseData expense;
  final List<WidgetHabitItem> habits;
  final WidgetThemeData theme;

  const WidgetSnapshot({
    this.schema = kWidgetSnapshotSchema,
    required this.signedIn,
    required this.updatedAt,
    required this.tasksToday,
    required this.tasksTotal,
    required this.tasksDone,
    required this.killIdleUnlocked,
    required this.killIdleRemaining,
    required this.exams,
    required this.assignments,
    required this.expense,
    required this.habits,
    required this.theme,
  });

  Map<String, dynamic> toJson() => {
        'schema': schema,
        'signed_in': signedIn,
        'updated_at': updatedAt,
        'tasks_today': tasksToday.map((t) => t.toJson()).toList(),
        'tasks_total': tasksTotal,
        'tasks_done': tasksDone,
        'kill_idle_unlocked': killIdleUnlocked,
        'kill_idle_remaining': killIdleRemaining,
        'exams': exams.map((e) => e.toJson()).toList(),
        'assignments': assignments.map((a) => a.toJson()).toList(),
        'expense': expense.toJson(),
        'habits': habits.map((h) => h.toJson()).toList(),
        'theme': theme.toJson(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory WidgetSnapshot.fromJson(Map<String, dynamic> json) {
    final tasksList = (json['tasks_today'] as List<dynamic>?)
            ?.map((e) => WidgetTaskItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
    final examsList = (json['exams'] as List<dynamic>?)
            ?.map((e) => WidgetAcademicItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
    final assignmentsList = (json['assignments'] as List<dynamic>?)
            ?.map((e) => WidgetAcademicItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
    final habitsList = (json['habits'] as List<dynamic>?)
            ?.map((e) => WidgetHabitItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];

    return WidgetSnapshot(
      schema: (json['schema'] as num?)?.toInt() ?? kWidgetSnapshotSchema,
      signedIn: json['signed_in'] as bool? ?? false,
      updatedAt: json['updated_at'] as String? ?? '',
      tasksToday: tasksList,
      tasksTotal: (json['tasks_total'] as num?)?.toInt() ?? tasksList.length,
      tasksDone: (json['tasks_done'] as num?)?.toInt() ??
          tasksList.where((t) => t.done).length,
      killIdleUnlocked: json['kill_idle_unlocked'] as bool? ?? false,
      killIdleRemaining: (json['kill_idle_remaining'] as num?)?.toInt() ?? 0,
      exams: examsList,
      assignments: assignmentsList,
      expense: json['expense'] is Map<String, dynamic>
          ? WidgetExpenseData.fromJson(json['expense'] as Map<String, dynamic>)
          : WidgetExpenseData.empty(),
      habits: habitsList,
      theme: json['theme'] is Map<String, dynamic>
          ? WidgetThemeData.fromJson(json['theme'] as Map<String, dynamic>)
          : WidgetThemeData.fallback(),
    );
  }

  factory WidgetSnapshot.fromJsonString(String jsonStr) {
    try {
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      return WidgetSnapshot.fromJson(decoded);
    } catch (_) {
      return WidgetSnapshot.signedOut();
    }
  }

  factory WidgetSnapshot.signedOut() {
    return WidgetSnapshot(
      schema: kWidgetSnapshotSchema,
      signedIn: false,
      updatedAt: DateTime.now().toIso8601String(),
      tasksToday: const [],
      tasksTotal: 0,
      tasksDone: 0,
      killIdleUnlocked: false,
      killIdleRemaining: 0,
      exams: const [],
      assignments: const [],
      expense: WidgetExpenseData.empty(),
      habits: const [],
      theme: WidgetThemeData.fallback(),
    );
  }
}
