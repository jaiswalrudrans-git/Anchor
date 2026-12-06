import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/theme.dart';
import '../core/utils/app_log.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/streak_utils.dart';
import '../providers/academics_providers.dart';
import '../providers/expenses_providers.dart';
import '../providers/habits_providers.dart';
import '../providers/home_providers.dart';
import 'widget_snapshot.dart';

/// Central synchronization service between Anchor in-app state and
/// Android Home-Screen widgets via the `home_widget` package.
class WidgetSyncService {
  static const String keyWidgetData = 'anchor_widget_data';
  static const String keyPendingOps = 'widget_pending_ops';

  static const List<String> widgetProviderNames = [
    'TodayTasksWidgetProvider',
    'TaskProgressWidgetProvider',
    'AddTaskWidgetProvider',
    'UpcomingExamsWidgetProvider',
    'AssignmentsDueWidgetProvider',
    'AddAcademicWidgetProvider',
    'KillIdleWidgetProvider',
    'ExpenseBalanceWidgetProvider',
    'SpendingBarWidgetProvider',
    'AddExpenseWidgetProvider',
    'HabitChecklistWidgetProvider',
    'HabitStreaksWidgetProvider',
  ];

  Timer? _debounceTimer;

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// Helper to convert a Color to 8-character uppercase hex string (#AARRGGBB).
  static String colorToHex(Color color) {
    final a = (color.a * 255.0).round().toRadixString(16).padLeft(2, '0');
    final r = (color.r * 255.0).round().toRadixString(16).padLeft(2, '0');
    final g = (color.g * 255.0).round().toRadixString(16).padLeft(2, '0');
    final b = (color.b * 255.0).round().toRadixString(16).padLeft(2, '0');
    return '#$a$r$g$b'.toUpperCase();
  }

  /// Debounces and syncs widget snapshot from current Riverpod container.
  void scheduleSync(WidgetRef ref) {
    if (!isSupported) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      syncNow(ref);
    });
  }

  /// Immediate sync from current Riverpod WidgetRef.
  Future<void> syncNow(WidgetRef ref) async {
    if (!isSupported) return;
    try {
      final snapshot = buildSnapshot(ref);
      await saveAndNotify(snapshot);
    } catch (e, stack) {
      AppLog.e('WidgetSyncService: Error during syncNow', e, stack);
    }
  }

  /// Builds a [WidgetSnapshot] from Riverpod provider reads.
  WidgetSnapshot buildSnapshot(WidgetRef ref) {
    final today = AppDateUtils.today();

    // 1. Tasks
    final todaysTodos = ref.read(todaysTodosProvider);
    final isUnlocked = isKillIdleUnlocked(todaysTodos);
    final remainingCount = todaysTodos.where((t) => !t.isCompleted).length;

    final taskItems = todaysTodos
        .map((t) => WidgetTaskItem(
              id: t.id,
              title: t.title,
              done: t.isCompleted,
            ))
        .toList();

    // 2. Academics (Upcoming exams & assignments)
    final academicItems = ref.read(academicItemsProvider).value ?? [];
    final subjects = ref.read(subjectsProvider).value ?? [];
    final subjectMap = {for (final s in subjects) s.id: s.name};

    // Filter pending and upcoming items (from today onwards or overdue pending)
    final pendingAcademic = academicItems
        .where((a) => !a.isCompleted)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final exams = pendingAcademic
        .where((a) => a.itemType == 'exam')
        .take(3)
        .map((e) => WidgetAcademicItem(
              id: e.id,
              title: e.title,
              subject: subjectMap[e.subjectId] ?? 'Exam',
              date: AppDateUtils.formatDbDate(e.dueDate),
              itemType: 'exam',
              isCompleted: e.isCompleted,
            ))
        .toList();

    final assignments = pendingAcademic
        .where((a) => a.itemType == 'assignment')
        .take(3)
        .map((a) => WidgetAcademicItem(
              id: a.id,
              title: a.title,
              subject: subjectMap[a.subjectId] ?? 'Assignment',
              date: AppDateUtils.formatDbDate(a.dueDate),
              itemType: 'assignment',
              isCompleted: a.isCompleted,
            ))
        .toList();

    // 3. Expenses
    final settings = ref.read(expenseSettingsProvider).value;
    final spent = ref.read(currentMonthSpentProvider);
    final remaining = ref.read(currentMonthRemainingBalanceProvider);
    final allowance = settings?.monthlyAllowance ?? 0.0;

    final expenseData = WidgetExpenseData(
      allowance: allowance,
      spent: spent,
      remaining: remaining,
      currencySymbol: '₹',
      hasAllowance: allowance > 0,
    );

    // 4. Habits
    final habits = ref.read(habitsProvider).value ?? [];
    final habitLogs = ref.read(habitLogsProvider).value ?? [];

    final habitItems = habits.take(6).map((h) {
      final logsForHabit = habitLogs
          .where((l) => l.habitId == h.id)
          .map((l) => AppDateUtils.dateOnly(l.logDate))
          .toSet();
      final doneToday = logsForHabit.contains(today);
      final streak = StreakUtils.currentStreak(logsForHabit, today);

      final past7Days = List.generate(7, (i) {
        final d = today.subtract(Duration(days: 6 - i));
        return logsForHabit.contains(d);
      });

      return WidgetHabitItem(
        id: h.id,
        name: h.title,
        iconKey: h.icon,
        doneToday: doneToday,
        streak: streak,
        past7Days: past7Days,
      );
    }).toList();

    // 5. Theme
    final themeState = ref.read(themeControllerProvider);
    final lightPalette = AppPalette.light(themeState.accent);
    final darkPalette = AppPalette.dark(themeState.accent);

    final themeData = WidgetThemeData(
      accentLight: colorToHex(lightPalette.accent),
      accentDark: colorToHex(darkPalette.accent),
      onAccentLight: colorToHex(lightPalette.onAccent),
      onAccentDark: colorToHex(darkPalette.onAccent),
      accentSoftLight: colorToHex(lightPalette.accentSoft),
      accentSoftDark: colorToHex(darkPalette.accentSoft),
    );

    return WidgetSnapshot(
      schema: kWidgetSnapshotSchema,
      signedIn: true,
      updatedAt: DateTime.now().toIso8601String(),
      tasksToday: taskItems,
      tasksTotal: taskItems.length,
      tasksDone: taskItems.where((t) => t.done).length,
      killIdleUnlocked: isUnlocked,
      killIdleRemaining: remainingCount,
      exams: exams,
      assignments: assignments,
      expense: expenseData,
      habits: habitItems,
      theme: themeData,
    );
  }

  /// Writes snapshot to HomeWidget storage and notifies all 7 widget providers.
  Future<void> saveAndNotify(WidgetSnapshot snapshot) async {
    if (!isSupported) return;
    try {
      final jsonStr = snapshot.toJsonString();
      await HomeWidget.saveWidgetData<String>(keyWidgetData, jsonStr);
      await HomeWidget.saveWidgetData<int>('tasks_total', snapshot.tasksTotal);
      await HomeWidget.saveWidgetData<int>('tasks_done', snapshot.tasksDone);
      await HomeWidget.saveWidgetData<bool>(
          'kill_idle_unlocked', snapshot.killIdleUnlocked);
      await HomeWidget.saveWidgetData<bool>('signed_in', snapshot.signedIn);

      for (final provider in widgetProviderNames) {
        await HomeWidget.updateWidget(
          name: provider,
          androidName: provider,
        );
      }
    } catch (e, stack) {
      AppLog.e('WidgetSyncService: Error saving widget data', e, stack);
    }
  }

  /// Resets widgets to signed-out state.
  Future<void> clearSnapshotOnSignOut() async {
    if (!isSupported) return;
    try {
      final signedOut = WidgetSnapshot.signedOut();
      await saveAndNotify(signedOut);
    } catch (e) {
      AppLog.e('WidgetSyncService: Error clearing snapshot on sign out', e);
    }
  }

  /// Replays queued offline operations from widget interactions.
  Future<void> replayPendingOperations(WidgetRef ref) async {
    if (!isSupported) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(keyPendingOps);
      if (raw == null || raw.isEmpty) return;

      final List<dynamic> ops = jsonDecode(raw) as List<dynamic>;
      if (ops.isEmpty) return;

      AppLog.d('WidgetSyncService: Replaying ${ops.length} pending widget ops');

      for (final op in ops) {
        if (op is! Map<String, dynamic>) continue;
        final type = op['type'] as String?;
        final id = op['id'] as String?;
        if (id == null) continue;

        if (type == 'task') {
          await ref.read(todosProvider.notifier).toggleComplete(id);
        } else if (type == 'habit') {
          await ref.read(habitLogsProvider.notifier).toggleToday(id);
        }
      }

      await prefs.remove(keyPendingOps);
      await syncNow(ref);
    } catch (e, stack) {
      AppLog.e('WidgetSyncService: Error replaying pending operations', e, stack);
    }
  }
}

/// Riverpod provider for singleton [WidgetSyncService].
final widgetSyncServiceProvider = Provider<WidgetSyncService>((ref) {
  return WidgetSyncService();
});
