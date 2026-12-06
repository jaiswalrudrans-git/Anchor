import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/utils/app_log.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/streak_utils.dart';
import '../models/habit.dart';
import '../models/habit_log.dart';
import 'notification_providers.dart';

const _uuid = Uuid();

SupabaseClient? get _supabase {
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
}

// =============================================================================
// 1. HABITS NOTIFIER & PROVIDER
// =============================================================================

class HabitsNotifier extends AsyncNotifier<List<Habit>> {
  @override
  Future<List<Habit>> build() async {
    return _fetchHabits();
  }

  Future<List<Habit>> _fetchHabits() async {
    final client = _supabase;
    if (client == null) return [];

    final user = client.auth.currentUser;
    if (user == null) return [];

    try {
      final response = await client
          .from('habits')
          .select()
          .order('created_at', ascending: true);

      final List<dynamic> data = response as List<dynamic>;
      return data
          .map((json) => Habit.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      AppLog.e('HabitsNotifier._fetchHabits error', e);
      return [];
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _fetchHabits());
  }

  Future<Habit> createHabit(
    String title, {
    String icon = 'check_circle',
    int daysPerWeek = 7,
    List<int>? scheduledDays,
    bool reminderEnabled = false,
    String? reminderTime,
    int reminderRepeatCount = 1,
    String? reminderUntil,
  }) async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Habit title cannot be empty');
    }

    final newHabit = Habit(
      id: _uuid.v4(),
      userId: user?.id ?? 'test_user',
      title: trimmed,
      icon: icon,
      createdAt: DateTime.now(),
      daysPerWeek: daysPerWeek,
      scheduledDays: scheduledDays,
      reminderEnabled: reminderEnabled,
      reminderTime: reminderTime,
      reminderRepeatCount: reminderRepeatCount,
      reminderUntil: reminderUntil,
    );

    final current = state.value ?? [];
    state = AsyncData([...current, newHabit]);

    if (client != null && user != null) {
      try {
        await client.from('habits').insert(newHabit.toJson());
      } catch (e) {
        state = AsyncData(current);
        AppLog.e('createHabit error', e);
        rethrow;
      }
    }

    ref.read(notificationDebouncedSyncProvider)();
    return newHabit;
  }

  Future<void> editHabit(
    String id, {
    required String title,
    required String icon,
    int? daysPerWeek,
    List<int>? scheduledDays,
    bool? reminderEnabled,
    String? reminderTime,
    bool clearReminderTime = false,
    int? reminderRepeatCount,
    String? reminderUntil,
    bool clearReminderUntil = false,
  }) async {
    final client = _supabase;
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Habit title cannot be empty');
    }

    final current = state.value ?? [];
    final index = current.indexWhere((h) => h.id == id);
    if (index == -1) return;

    final updated = current[index].copyWith(
      title: trimmed,
      icon: icon,
      daysPerWeek: daysPerWeek,
      scheduledDays: scheduledDays,
      reminderEnabled: reminderEnabled,
      reminderTime: reminderTime,
      clearReminderTime: clearReminderTime,
      reminderRepeatCount: reminderRepeatCount,
      reminderUntil: reminderUntil,
      clearReminderUntil: clearReminderUntil,
    );
    final updatedList = List<Habit>.from(current);
    updatedList[index] = updated;

    state = AsyncData(updatedList);

    if (client != null) {
      try {
        await client
            .from('habits')
            .update({
              'title': updated.title,
              'icon': updated.icon,
              'days_per_week': updated.daysPerWeek,
              'scheduled_days': updated.scheduledDays,
              'reminder_enabled': updated.reminderEnabled,
              'reminder_time': updated.reminderTime,
              'reminder_repeat_count': updated.reminderRepeatCount,
              'reminder_until': updated.reminderUntil,
            })
            .eq('id', id);
      } catch (e) {
        state = AsyncData(current);
        AppLog.e('editHabit error', e);
        rethrow;
      }
    }

    ref.read(notificationDebouncedSyncProvider)();
  }

  Future<void> updateHabitReminder(
    String id, {
    required bool enabled,
    String? time,
    int repeatCount = 1,
    String? until,
  }) async {
    final current = state.value ?? [];
    final index = current.indexWhere((h) => h.id == id);
    if (index == -1) return;
    final habit = current[index];
    await editHabit(
      id,
      title: habit.title,
      icon: habit.icon,
      daysPerWeek: habit.daysPerWeek,
      scheduledDays: habit.scheduledDays,
      reminderEnabled: enabled,
      reminderTime: time,
      clearReminderTime: time == null,
      reminderRepeatCount: repeatCount,
      reminderUntil: until,
      clearReminderUntil: until == null,
    );
  }

  Future<void> setSameReminderTimeForAll(String time) async {
    final current = state.value ?? [];
    for (final habit in current) {
      await updateHabitReminder(
        habit.id,
        enabled: true,
        time: time,
        repeatCount: 1,
        until: null,
      );
    }
  }

  Future<void> restoreHabit(Habit habit, {List<HabitLog>? logs}) async {
    final client = _supabase;
    final current = state.value ?? [];
    if (!current.any((h) => h.id == habit.id)) {
      state = AsyncData([...current, habit]);
    }

    if (logs != null && logs.isNotEmpty) {
      ref.read(habitLogsProvider.notifier).restoreLogs(logs);
    }

    if (client != null) {
      try {
        await client.from('habits').upsert(habit.toJson());
      } catch (e) {
        AppLog.e('restoreHabit error', e);
      }
    }

    ref.read(notificationDebouncedSyncProvider)();
  }

  Future<void> deleteHabit(String habitId) async {
    final client = _supabase;
    final current = state.value ?? [];
    final updated = current.where((h) => h.id != habitId).toList();
    state = AsyncData(updated);

    // Also remove logs for this habit optimistically
    ref.read(habitLogsProvider.notifier).removeLogsForHabit(habitId);

    if (client != null) {
      try {
        await client.from('habits').delete().eq('id', habitId);
      } catch (e) {
        state = AsyncData(current);
        AppLog.e('deleteHabit error', e);
        rethrow;
      }
    }

    ref.read(notificationDebouncedSyncProvider)();
  }
}

final habitsProvider = AsyncNotifierProvider<HabitsNotifier, List<Habit>>(() {
  return HabitsNotifier();
});

// =============================================================================
// 2. HABIT LOGS NOTIFIER & PROVIDER
// =============================================================================

class HabitLogsNotifier extends AsyncNotifier<List<HabitLog>> {
  @override
  Future<List<HabitLog>> build() async {
    return _fetchLogs();
  }

  Future<List<HabitLog>> _fetchLogs() async {
    final client = _supabase;
    if (client == null) return [];

    final user = client.auth.currentUser;
    if (user == null) return [];

    try {
      final response = await client
          .from('habit_logs')
          .select()
          .order('log_date', ascending: true);

      final List<dynamic> data = response as List<dynamic>;
      return data
          .map((json) => HabitLog.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      AppLog.e('HabitLogsNotifier._fetchLogs error', e);
      return [];
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _fetchLogs());
  }

  void removeLogsForHabit(String habitId) {
    final current = state.value ?? [];
    final filtered = current.where((log) => log.habitId != habitId).toList();
    state = AsyncData(filtered);
  }

  /// Toggles today's log for the given habit.
  Future<void> toggleToday(String habitId, {String? note}) async {
    await toggleDate(habitId, AppDateUtils.today(), note: note);
  }

  /// Toggles log for a specific date (past or today only).
  /// Future dates are ignored.
  /// Uses upsert with ignore-duplicates or delete against UNIQUE(habit_id, log_date).
  Future<void> toggleDate(String habitId, DateTime date, {String? note}) async {
    final dDate = AppDateUtils.dateOnly(date);
    final dToday = AppDateUtils.today();

    // Cannot log future dates
    if (dDate.isAfter(dToday)) return;

    final client = _supabase;
    final user = client?.auth.currentUser;
    final dateStr = AppDateUtils.formatDbDate(dDate);

    final currentLogs = state.value ?? [];
    final existingIndex = currentLogs.indexWhere(
      (l) => l.habitId == habitId && AppDateUtils.dateOnly(l.logDate) == dDate,
    );

    if (existingIndex != -1) {
      // Currently logged -> DELETE log
      final updatedLogs = List<HabitLog>.from(currentLogs)
        ..removeAt(existingIndex);
      state = AsyncData(updatedLogs);

      if (client != null && user != null) {
        try {
          await client
              .from('habit_logs')
              .delete()
              .eq('habit_id', habitId)
              .eq('log_date', dateStr);
        } catch (e) {
          state = AsyncData(currentLogs);
          AppLog.e('toggleDate delete error', e);
          rethrow;
        }
      }
    } else {
      // Currently unlogged -> INSERT log
      final newLog = HabitLog(
        id: _uuid.v4(),
        userId: user?.id ?? 'test_user',
        habitId: habitId,
        logDate: dDate,
        note: note,
      );

      final updatedLogs = List<HabitLog>.from(currentLogs)..add(newLog);
      state = AsyncData(updatedLogs);

      if (client != null && user != null) {
        try {
          await client
              .from('habit_logs')
              .upsert(
                newLog.toJson(),
                onConflict: 'habit_id,log_date',
                ignoreDuplicates: true,
              );
        } catch (e) {
          state = AsyncData(currentLogs);
          AppLog.e('toggleDate insert error', e);
          rethrow;
        }
      }
    }

    ref.read(notificationDebouncedSyncProvider)();
  }

  /// Sets or updates a note for a habit on a given date.
  /// If the habit was not yet checked for that date, checks it.
  Future<void> setNote(String habitId, DateTime date, String note) async {
    final dDate = AppDateUtils.dateOnly(date);
    final dToday = AppDateUtils.today();
    if (dDate.isAfter(dToday)) return;

    final client = _supabase;
    final user = client?.auth.currentUser;
    final dateStr = AppDateUtils.formatDbDate(dDate);

    final currentLogs = state.value ?? [];
    final existingIndex = currentLogs.indexWhere(
      (l) => l.habitId == habitId && AppDateUtils.dateOnly(l.logDate) == dDate,
    );

    if (existingIndex != -1) {
      final updated = currentLogs[existingIndex].copyWith(note: note);
      final updatedLogs = List<HabitLog>.from(currentLogs)..[existingIndex] = updated;
      state = AsyncData(updatedLogs);

      if (client != null && user != null) {
        try {
          await client
              .from('habit_logs')
              .update({'note': note})
              .eq('habit_id', habitId)
              .eq('log_date', dateStr);
        } catch (e) {
          state = AsyncData(currentLogs);
          AppLog.e('setNote error', e);
          rethrow;
        }
      }
    } else {
      final newLog = HabitLog(
        id: _uuid.v4(),
        userId: user?.id ?? 'test_user',
        habitId: habitId,
        logDate: dDate,
        note: note,
      );

      final updatedLogs = List<HabitLog>.from(currentLogs)..add(newLog);
      state = AsyncData(updatedLogs);

      if (client != null && user != null) {
        try {
          await client.from('habit_logs').upsert(
                newLog.toJson(),
                onConflict: 'habit_id,log_date',
              );
        } catch (e) {
          state = AsyncData(currentLogs);
          AppLog.e('setNote insert error', e);
          rethrow;
        }
      }
    }

    ref.read(notificationDebouncedSyncProvider)();
  }

  void restoreLogs(List<HabitLog> logs) {
    final current = state.value ?? [];
    final currentIds = current.map((l) => l.id).toSet();
    final toAdd = logs.where((l) => !currentIds.contains(l.id)).toList();
    if (toAdd.isNotEmpty) {
      state = AsyncData([...current, ...toAdd]);
      final client = _supabase;
      if (client != null) {
        for (final log in toAdd) {
          client.from('habit_logs').upsert(
                log.toJson(),
                onConflict: 'habit_id,log_date',
                ignoreDuplicates: true,
              );
        }
      }
    }
  }

  List<HabitLog> getLogsForHabit(String habitId) {
    final current = state.value ?? [];
    return current.where((l) => l.habitId == habitId).toList();
  }
}

final habitLogsProvider =
    AsyncNotifierProvider<HabitLogsNotifier, List<HabitLog>>(() {
      return HabitLogsNotifier();
    });

// =============================================================================
// 3. HABIT LOGS MAP PROVIDER
// habitId -> Set of normalized date-only log dates
// =============================================================================

final habitLogsMapProvider = Provider<Map<String, Set<DateTime>>>((ref) {
  final logsAsync = ref.watch(habitLogsProvider);
  final logs = logsAsync.value ?? [];
  final map = <String, Set<DateTime>>{};

  for (final log in logs) {
    map
        .putIfAbsent(log.habitId, () => <DateTime>{})
        .add(AppDateUtils.dateOnly(log.logDate));
  }

  return map;
});

// =============================================================================
// 4. HABIT STREAK PROVIDER (family by habitId)
// =============================================================================

final habitStreakProvider = Provider.family<int, String>((ref, habitId) {
  final logsMap = ref.watch(habitLogsMapProvider);
  final logged = logsMap[habitId] ?? <DateTime>{};
  final habits = ref.watch(habitsProvider).value ?? [];
  final habit = habits.where((h) => h.id == habitId).firstOrNull;
  return StreakUtils.currentStreak(
    logged,
    AppDateUtils.today(),
    scheduledDays: habit?.scheduledDays,
  );
});

// =============================================================================
// 4B. HABIT CARD STATS PROVIDER
// =============================================================================

@immutable
class HabitCardStats {
  final int streak;
  final int bestStreak;
  final int thisMonthCompleted;
  final int thisMonthTarget;
  final int thisMonthPercent;
  final int allTimeCompletions;
  final int thirtyDayPercent;
  final int ninetyDayPercent;

  const HabitCardStats({
    required this.streak,
    required this.bestStreak,
    required this.thisMonthCompleted,
    required this.thisMonthTarget,
    required this.thisMonthPercent,
    required this.allTimeCompletions,
    required this.thirtyDayPercent,
    required this.ninetyDayPercent,
  });
}

final habitCardStatsProvider =
    Provider.family<HabitCardStats, String>((ref, habitId) {
  final habits = ref.watch(habitsProvider).value ?? [];
  final habit = habits.where((h) => h.id == habitId).firstOrNull;
  final logsMap = ref.watch(habitLogsMapProvider);
  final logged = logsMap[habitId] ?? <DateTime>{};
  final today = AppDateUtils.today();

  final scheduledDays = habit?.scheduledDays;
  final createdDate = habit?.createdAt;

  final streak = StreakUtils.currentStreak(
    logged,
    today,
    scheduledDays: scheduledDays,
  );
  final best = StreakUtils.bestStreak(
    logged,
    today,
    createdDate: createdDate,
    scheduledDays: scheduledDays,
  );
  final monthStats = StreakUtils.thisMonthStats(
    logged: logged,
    today: today,
    createdDate: createdDate,
    scheduledDays: scheduledDays,
  );
  final thirtyDay = StreakUtils.completionPercentageForDays(
    logged: logged,
    today: today,
    days: 30,
    createdDate: createdDate,
    scheduledDays: scheduledDays,
  );
  final ninetyDay = StreakUtils.completionPercentageForDays(
    logged: logged,
    today: today,
    days: 90,
    createdDate: createdDate,
    scheduledDays: scheduledDays,
  );

  return HabitCardStats(
    streak: streak,
    bestStreak: best,
    thisMonthCompleted: monthStats.completed,
    thisMonthTarget: monthStats.target,
    thisMonthPercent: monthStats.percent,
    allTimeCompletions: logged.length,
    thirtyDayPercent: thirtyDay,
    ninetyDayPercent: ninetyDay,
  );
});

// =============================================================================
// 4C. HABIT HEATMAP DATA (Memoized per habit & week column count)
// =============================================================================

enum HeatmapCellState {
  done,
  notDoneScheduled,
  notScheduled,
  todayDone,
  todayUndone,
  future,
}

@immutable
class HeatmapCellData {
  final DateTime date;
  final HeatmapCellState state;
  final String? note;

  const HeatmapCellData({
    required this.date,
    required this.state,
    this.note,
  });

  bool get isDone =>
      state == HeatmapCellState.done || state == HeatmapCellState.todayDone;
  bool get isToday =>
      state == HeatmapCellState.todayDone ||
      state == HeatmapCellState.todayUndone;
  bool get isScheduled =>
      state != HeatmapCellState.notScheduled &&
      state != HeatmapCellState.future;
}

@immutable
class HabitHeatmapData {
  final int weekColumns;
  final DateTime startDate;
  final DateTime endDate;
  final List<List<HeatmapCellData>> columns;
  final Map<int, String> monthLabels;

  const HabitHeatmapData({
    required this.weekColumns,
    required this.startDate,
    required this.endDate,
    required this.columns,
    required this.monthLabels,
  });
}

HabitHeatmapData computeHabitHeatmapData({
  required Habit? habit,
  required List<HabitLog> logs,
  required DateTime today,
  required int weeks,
}) {
  final dToday = AppDateUtils.dateOnly(today);
  final thisWeekMonday = AppDateUtils.startOfWeek(dToday);
  final startMonday = thisWeekMonday.subtract(Duration(days: (weeks - 1) * 7));
  final endSunday = thisWeekMonday.add(const Duration(days: 6));

  final logMap = <DateTime, HabitLog>{};
  for (final l in logs) {
    logMap[AppDateUtils.dateOnly(l.logDate)] = l;
  }

  final columns = <List<HeatmapCellData>>[];
  final monthLabels = <int, String>{};
  int lastMonth = -1;

  for (int c = 0; c < weeks; c++) {
    final colMonday = startMonday.add(Duration(days: c * 7));
    final colCells = <HeatmapCellData>[];

    for (int r = 0; r < 7; r++) {
      final cellDate = colMonday.add(Duration(days: r));
      if (cellDate.month != lastMonth) {
        if (!monthLabels.containsKey(c)) {
          monthLabels[c] = DateFormat('MMM').format(cellDate);
        }
        lastMonth = cellDate.month;
      }

      final log = logMap[cellDate];
      final isLogged = log != null;
      final note = log?.note;

      final HeatmapCellState cellState;
      if (cellDate.isAfter(dToday)) {
        cellState = HeatmapCellState.future;
      } else if (cellDate == dToday) {
        cellState = isLogged
            ? HeatmapCellState.todayDone
            : HeatmapCellState.todayUndone;
      } else {
        final isScheduled =
            habit == null || habit.isScheduledForWeekday(cellDate.weekday);
        if (isLogged) {
          cellState = HeatmapCellState.done;
        } else if (isScheduled) {
          cellState = HeatmapCellState.notDoneScheduled;
        } else {
          cellState = HeatmapCellState.notScheduled;
        }
      }

      colCells.add(HeatmapCellData(
        date: cellDate,
        state: cellState,
        note: note,
      ));
    }
    columns.add(colCells);
  }

  return HabitHeatmapData(
    weekColumns: weeks,
    startDate: startMonday,
    endDate: endSunday,
    columns: columns,
    monthLabels: monthLabels,
  );
}

final habitHeatmapDataProvider = Provider.family<
    HabitHeatmapData,
    ({String habitId, int weeks})>((ref, arg) {
  final habits = ref.watch(habitsProvider).value ?? [];
  final habit = habits.where((h) => h.id == arg.habitId).firstOrNull;
  final logs = ref.watch(habitLogsProvider).value ?? [];
  final habitLogs = logs.where((l) => l.habitId == arg.habitId).toList();
  final today = AppDateUtils.today();

  return computeHabitHeatmapData(
    habit: habit,
    logs: habitLogs,
    today: today,
    weeks: arg.weeks,
  );
});

// =============================================================================
// 4D. HABIT NOTES PROVIDER (Recent notes newest first)
// =============================================================================

final habitNotesProvider =
    Provider.family<List<HabitLog>, String>((ref, habitId) {
  final logs = ref.watch(habitLogsProvider).value ?? [];
  final withNotes = logs
      .where((l) =>
          l.habitId == habitId &&
          l.note != null &&
          l.note!.trim().isNotEmpty)
      .toList();
  withNotes.sort((a, b) => b.logDate.compareTo(a.logDate));
  return withNotes;
});

// =============================================================================
// 5. SELECTED WEEK START PROVIDER (Weekly Report navigation)
// =============================================================================

class SelectedWeekStartNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    return AppDateUtils.startOfWeek(AppDateUtils.today());
  }

  void previousWeek() {
    state = state.subtract(const Duration(days: 7));
  }

  void nextWeek() {
    final next = state.add(const Duration(days: 7));
    final currentWeek = AppDateUtils.startOfWeek(AppDateUtils.today());
    // Cannot navigate into the future
    if (!next.isAfter(currentWeek)) {
      state = next;
    }
  }

  void resetToCurrent() {
    state = AppDateUtils.startOfWeek(AppDateUtils.today());
  }
}

final selectedWeekStartProvider =
    NotifierProvider<SelectedWeekStartNotifier, DateTime>(() {
      return SelectedWeekStartNotifier();
    });

// =============================================================================
// 6. MONTHLY REALITY REPORT PROVIDER
// Aggregated stats for current month across all habits
// =============================================================================

final monthlyRealityReportProvider = Provider<MonthStats>((ref) {
  final habits = ref.watch(habitsProvider).value ?? [];
  final logsMap = ref.watch(habitLogsMapProvider);
  final today = AppDateUtils.today();
  final monthStart = DateTime(today.year, today.month, 1);

  if (habits.isEmpty) {
    return const MonthStats(
      completions: 0,
      eligibleDays: 0,
      missedDays: 0,
      rebounds: 0,
      percentage: 0.0,
    );
  }

  int totalCompletions = 0;
  int totalMissed = 0;
  int totalRebounds = 0;
  int totalEligible = 0;

  for (final habit in habits) {
    final logged = logsMap[habit.id] ?? <DateTime>{};
    final stats = StreakUtils.monthStats(
      logged: logged,
      monthStart: monthStart,
      today: today,
      createdDate: habit.createdAt,
    );
    totalCompletions += stats.completions;
    totalMissed += stats.missedDays;
    totalRebounds += stats.rebounds;
    totalEligible += stats.eligibleDays;
  }

  final percentage = totalEligible > 0
      ? (totalCompletions / totalEligible) * 100.0
      : 0.0;

  return MonthStats(
    completions: totalCompletions,
    eligibleDays: totalEligible,
    missedDays: totalMissed,
    rebounds: totalRebounds,
    percentage: percentage,
  );
});

// =============================================================================
// 7. WEEKLY HABIT STATS PROVIDER & DATA CLASS
// =============================================================================

@immutable
class WeeklyHabitReportData {
  final Habit habit;
  final WeekStats stats;
  final int? prevWeekCompletions;
  final int? diff;
  final String comparisonText;
  final int currentStreak;

  const WeeklyHabitReportData({
    required this.habit,
    required this.stats,
    required this.prevWeekCompletions,
    required this.diff,
    required this.comparisonText,
    required this.currentStreak,
  });
}

final weeklyHabitStatsProvider =
    Provider.family<WeeklyHabitReportData?, String>((ref, habitId) {
      final habits = ref.watch(habitsProvider).value ?? [];
      final habitIndex = habits.indexWhere((h) => h.id == habitId);
      if (habitIndex == -1) return null;

      final habit = habits[habitIndex];
      final logsMap = ref.watch(habitLogsMapProvider);
      final logged = logsMap[habitId] ?? <DateTime>{};
      final today = AppDateUtils.today();
      final weekStart = ref.watch(selectedWeekStartProvider);

      final stats = StreakUtils.weekStats(
        logged: logged,
        weekStart: weekStart,
        today: today,
        createdDate: habit.createdAt,
      );

      final streak = StreakUtils.currentStreak(logged, today);

      // Check previous week
      final prevWeekStart = weekStart.subtract(const Duration(days: 7));
      final prevWeekEnd = prevWeekStart.add(const Duration(days: 6));
      final createdDateOnly = AppDateUtils.dateOnly(habit.createdAt);

      int? prevCompletions;
      int? diff;
      String comparisonText = '';

      // Only compare if habit existed during previous week (i.e. created on or before prevWeekEnd)
      if (!createdDateOnly.isAfter(prevWeekEnd)) {
        final prevStats = StreakUtils.weekStats(
          logged: logged,
          weekStart: prevWeekStart,
          today: today,
          createdDate: habit.createdAt,
        );
        prevCompletions = prevStats.completions;
        diff = stats.completions - prevCompletions;

        if (diff > 0) {
          comparisonText = '+$diff vs last week';
        } else if (diff < 0) {
          comparisonText = '$diff vs last week';
        } else {
          comparisonText = 'same';
        }
      }

      return WeeklyHabitReportData(
        habit: habit,
        stats: stats,
        prevWeekCompletions: prevCompletions,
        diff: diff,
        comparisonText: comparisonText,
        currentStreak: streak,
      );
    });

// =============================================================================
// 8. OVERALL WEEKLY SUMMARY PROVIDER
// =============================================================================

@immutable
class OverallWeeklySummary {
  final int totalCompletions;
  final Habit? bestHabit;
  final int bestHabitCompletions;
  final Habit? weakestHabit;
  final int weakestHabitCompletions;
  final bool hasHabitsThisWeek;

  const OverallWeeklySummary({
    required this.totalCompletions,
    this.bestHabit,
    this.bestHabitCompletions = 0,
    this.weakestHabit,
    this.weakestHabitCompletions = 0,
    this.hasHabitsThisWeek = false,
  });
}

final overallWeeklySummaryProvider = Provider<OverallWeeklySummary>((ref) {
  final habits = ref.watch(habitsProvider).value ?? [];
  final logsMap = ref.watch(habitLogsMapProvider);
  final weekStart = ref.watch(selectedWeekStartProvider);
  final weekEnd = weekStart.add(const Duration(days: 6));
  final today = AppDateUtils.today();

  if (habits.isEmpty) {
    return const OverallWeeklySummary(totalCompletions: 0);
  }

  // Filter habits that existed during or before this week
  final activeHabits = habits.where((h) {
    final created = AppDateUtils.dateOnly(h.createdAt);
    return !created.isAfter(weekEnd);
  }).toList();

  if (activeHabits.isEmpty) {
    return const OverallWeeklySummary(
      totalCompletions: 0,
      hasHabitsThisWeek: false,
    );
  }

  int totalCompletions = 0;
  Habit? best;
  int bestCount = -1;
  Habit? weakest;
  int weakestCount = 999999;

  for (final habit in activeHabits) {
    final logged = logsMap[habit.id] ?? <DateTime>{};
    final stats = StreakUtils.weekStats(
      logged: logged,
      weekStart: weekStart,
      today: today,
      createdDate: habit.createdAt,
    );

    totalCompletions += stats.completions;

    if (stats.completions > bestCount) {
      bestCount = stats.completions;
      best = habit;
    }

    if (stats.completions < weakestCount) {
      weakestCount = stats.completions;
      weakest = habit;
    }
  }

  return OverallWeeklySummary(
    totalCompletions: totalCompletions,
    bestHabit: best,
    bestHabitCompletions: bestCount >= 0 ? bestCount : 0,
    weakestHabit: weakest,
    weakestHabitCompletions: weakestCount < 999999 ? weakestCount : 0,
    hasHabitsThisWeek: true,
  );
});
