import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/services/notification_service.dart';
import '../core/utils/app_log.dart';
import '../models/notification_settings.dart';
import 'academics_providers.dart';
import 'expenses_providers.dart';
import 'habits_providers.dart';
import 'home_providers.dart';

/// Permission status enumeration for notifications.
enum NotificationPermissionStatus {
  notAsked,
  granted,
  denied,
  permanentlyDenied,
  systemOff,
}

class NotificationPermissionNotifier
    extends Notifier<NotificationPermissionStatus> {
  static const String prefPromptState = 'notif_prompt_state';
  static const String prefDeniedAt = 'notif_prompt_denied_at';

  @override
  NotificationPermissionStatus build() {
    return NotificationPermissionStatus.notAsked;
  }

  /// Checks stored preference and system notification settings.
  Future<void> checkPermission() async {
    final notifService = ref.read(notificationServiceProvider);
    if (kIsWeb || !notifService.isSupportedPlatform) {
      state = NotificationPermissionStatus.granted;
      return;
    }

    try {
      final systemEnabled = await notifService.areNotificationsEnabled();

      final prefs = await SharedPreferences.getInstance();
      final storedState = prefs.getString(prefPromptState);

      if (!systemEnabled) {
        if (storedState == 'granted') {
          state = NotificationPermissionStatus.systemOff;
        } else if (storedState == 'denied') {
          state = NotificationPermissionStatus.denied;
        } else if (storedState == 'permanently_denied') {
          state = NotificationPermissionStatus.permanentlyDenied;
        } else {
          state = NotificationPermissionStatus.notAsked;
        }
      } else {
        state = NotificationPermissionStatus.granted;
      }
    } catch (e) {
      AppLog.e('NotificationPermissionNotifier: checkPermission error', e);
    }
  }

  /// Whether the friendly pre-permission sheet should be presented to the user.
  Future<bool> shouldShowPrePermissionSheet() async {
    final notifService = ref.read(notificationServiceProvider);
    if (kIsWeb || !notifService.isSupportedPlatform) return false;

    try {
      final systemEnabled = await notifService.areNotificationsEnabled();
      if (systemEnabled) return false;

      final prefs = await SharedPreferences.getInstance();
      final storedState = prefs.getString(prefPromptState);

      if (storedState == null || storedState == 'not_asked') {
        return true;
      }

      if (storedState == 'denied') {
        final deniedAtStr = prefs.getString(prefDeniedAt);
        if (deniedAtStr != null) {
          final deniedAt = DateTime.tryParse(deniedAtStr);
          if (deniedAt != null) {
            final days = DateTime.now().difference(deniedAt).inDays;
            if (days >= 7) {
              return true;
            }
          }
        }
      }

      return false;
    } catch (e) {
      AppLog.e(
        'NotificationPermissionNotifier: shouldShowPrePermissionSheet error',
        e,
      );
      return false;
    }
  }

  /// User selected "Turn on reminders": triggers system dialog on Android 13+.
  Future<bool> requestPermission() async {
    final notifService = ref.read(notificationServiceProvider);
    if (kIsWeb || !notifService.isSupportedPlatform) {
      state = NotificationPermissionStatus.granted;
      return true;
    }

    try {
      final granted = await notifService.requestNotificationsPermission();
      final prefs = await SharedPreferences.getInstance();

      if (granted) {
        await prefs.setString(prefPromptState, 'granted');
        await prefs.remove(prefDeniedAt);
        state = NotificationPermissionStatus.granted;

        await ref
            .read(notificationSettingsProvider.notifier)
            .applyFirstGrantDefaults();

        ref.read(notificationDebouncedSyncProvider)();
        return true;
      } else {
        final systemEnabled = await notifService.areNotificationsEnabled();
        await prefs.setString(prefPromptState, 'denied');
        await prefs.setString(prefDeniedAt, DateTime.now().toIso8601String());

        if (!systemEnabled) {
          state = NotificationPermissionStatus.denied;
        }
        return false;
      }
    } catch (e) {
      AppLog.e('NotificationPermissionNotifier: requestPermission error', e);
      return false;
    }
  }

  /// User tapped "Not now" on the pre-permission sheet.
  Future<void> dismissNotNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefPromptState, 'denied');
      await prefs.setString(prefDeniedAt, DateTime.now().toIso8601String());
      state = NotificationPermissionStatus.denied;
    } catch (e) {
      AppLog.e('NotificationPermissionNotifier: dismissNotNow error', e);
    }
  }
}

final notificationPermissionProvider =
    NotifierProvider<
      NotificationPermissionNotifier,
      NotificationPermissionStatus
    >(() {
      return NotificationPermissionNotifier();
    });

/// Manages NotificationSettings persistence, one-time v1->v2 migration, and Supabase sync.
class NotificationSettingsNotifier extends Notifier<NotificationSettings> {
  static const String prefSettingsKey = 'notif_settings_json';

  @override
  NotificationSettings build() {
    _loadFromLocal();
    return const NotificationSettings();
  }

  Future<void> _loadFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final migrated = prefs.getBool(NotificationService.v2MigratedPrefKey) ?? false;
      final raw = prefs.getString(prefSettingsKey);

      if (!migrated) {
        final migratedSettings = migrateV1Settings(raw, prefs);
        state = migratedSettings;
        await prefs.setString(prefSettingsKey, migratedSettings.serialize());
        await prefs.setBool(NotificationService.v2MigratedPrefKey, true);
        await ref.read(notificationServiceProvider).cancelAll();
        ref.read(notificationDebouncedSyncProvider)();
        return;
      }

      if (raw != null && raw.isNotEmpty) {
        state = NotificationSettings.deserialize(raw);
      }
    } catch (e) {
      AppLog.e('NotificationSettingsNotifier: _loadFromLocal error', e);
    }
  }

  /// Pure/helper migration from v1 `notif_settings_json` to v2 settings.
  static NotificationSettings migrateV1Settings(
    String? rawJson,
    SharedPreferences? prefs,
  ) {
    if (rawJson == null || rawJson.isEmpty) {
      return const NotificationSettings();
    }
    try {
      final map = jsonDecode(rawJson) as Map<String, dynamic>;

      // Save old per-habit configs so HabitsNotifier can migrate them to habits table
      final oldHabitConfigs = map['habit_configs'];
      if (oldHabitConfigs is Map && oldHabitConfigs.isNotEmpty && prefs != null) {
        prefs.setString(
          NotificationService.v2PendingHabitMigrationKey,
          jsonEncode(oldHabitConfigs),
        );
      }

      return NotificationSettings(
        examRemindersEnabled:
            map['exam_reminders_enabled'] as bool? ?? true,
        assignmentRemindersEnabled:
            map['assignment_reminders_enabled'] as bool? ?? true,
        overdueAssignmentNudge:
            map['overdue_assignment_nudge'] as bool? ?? false,
        habitRemindersEnabled:
            map['habit_reminders_enabled'] as bool? ?? true,
        expenseReminderEnabled:
            map['expense_reminder_enabled'] as bool? ?? true,
        expenseReminderTime:
            map['expense_reminder_time'] as String? ?? '21:00',
        creditBillReminderEnabled:
            map['credit_bill_reminder_enabled'] as bool? ?? false,
        dismissedBatteryTip:
            map['dismissed_battery_tip'] as bool? ?? false,
      );
    } catch (_) {
      return const NotificationSettings();
    }
  }

  Future<void> _save(NotificationSettings updated) async {
    state = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefSettingsKey, updated.serialize());
      _syncToCloud(updated);
      ref.read(notificationDebouncedSyncProvider)();
    } catch (e) {
      AppLog.e('NotificationSettingsNotifier: _save error', e);
    }
  }

  Future<void> _syncToCloud(NotificationSettings settings) async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user != null) {
        await client.auth.updateUser(
          UserAttributes(
            data: {'notification_settings': settings.toJson()},
          ),
        );
      }
    } catch (_) {
      // Silent on failure; local is source of truth
    }
  }

  Future<void> applyFirstGrantDefaults() async {
    final updated = state.copyWith(
      timedTaskRemindersEnabled: true,
      rolloverAlertEnabled: true,
      morningPlanEnabled: true,
      eveningNudgeEnabled: true,
      examRemindersEnabled: true,
      assignmentRemindersEnabled: true,
      habitRemindersEnabled: true,
      expenseReminderEnabled: true,
      weeklySummaryEnabled: true,
    );
    await _save(updated);
  }

  Future<void> toggleTimedTaskReminders(bool value) =>
      _save(state.copyWith(timedTaskRemindersEnabled: value));

  Future<void> toggleRolloverAlert(bool value) =>
      _save(state.copyWith(rolloverAlertEnabled: value));

  Future<void> toggleMorningPlan(bool value) =>
      _save(state.copyWith(morningPlanEnabled: value));

  Future<void> setMorningTime(String time) =>
      _save(state.copyWith(morningTime: time));

  Future<void> toggleEveningNudge(bool value) =>
      _save(state.copyWith(eveningNudgeEnabled: value));

  Future<void> setEveningTime(String time) =>
      _save(state.copyWith(eveningTime: time));

  Future<void> toggleExamReminders(bool value) =>
      _save(state.copyWith(examRemindersEnabled: value));

  Future<void> toggleAssignmentReminders(bool value) =>
      _save(state.copyWith(assignmentRemindersEnabled: value));

  Future<void> toggleOverdueNudge(bool value) =>
      _save(state.copyWith(overdueAssignmentNudge: value));

  Future<void> toggleHabitReminders(bool value) =>
      _save(state.copyWith(habitRemindersEnabled: value));

  Future<void> toggleExpenseReminder(bool value) =>
      _save(state.copyWith(expenseReminderEnabled: value));

  Future<void> setExpenseTime(String time) =>
      _save(state.copyWith(expenseReminderTime: time));

  Future<void> toggleWeeklySummary(bool value) =>
      _save(state.copyWith(weeklySummaryEnabled: value));

  Future<void> setWeeklySummaryWeekday(int weekday) =>
      _save(state.copyWith(weeklySummaryWeekday: weekday.clamp(1, 7)));

  Future<void> setWeeklySummaryTime(String time) =>
      _save(state.copyWith(weeklySummaryTime: time));

  Future<void> toggleCreditBillReminder(bool value) =>
      _save(state.copyWith(creditBillReminderEnabled: value));

  Future<void> dismissBatteryTip() =>
      _save(state.copyWith(dismissedBatteryTip: true));

  Future<void> markExactAlarmHintShown() =>
      _save(state.copyWith(exactAlarmHintShown: true));
}

final notificationSettingsProvider =
    NotifierProvider<NotificationSettingsNotifier, NotificationSettings>(() {
      return NotificationSettingsNotifier();
    });

/// Debounced synchronization provider (500 ms) to avoid thrashing on rapid edits.
final notificationDebouncedSyncProvider = Provider<void Function()>((ref) {
  Timer? debounceTimer;
  ref.onDispose(() => debounceTimer?.cancel());

  return () {
    debounceTimer?.cancel();
    debounceTimer = Timer(const Duration(milliseconds: 500), () {
      final notifService = ref.read(notificationServiceProvider);
      if (!notifService.isSupportedPlatform) return;

      final todos = ref.read(todosProvider).value ?? [];
      final academics = ref.read(academicItemsProvider).value ?? [];
      final habits = ref.read(habitsProvider).value ?? [];
      final habitLogs = ref.read(habitLogsProvider).value ?? [];
      final transactions = ref.read(allTransactionsProvider).value ?? [];
      final expenseSettings = ref.read(expenseSettingsProvider).value;
      final settings = ref.read(notificationSettingsProvider);

      final now = DateTime.now();
      final doneTodayMap = <String, bool>{};
      for (final log in habitLogs) {
        if (log.logDate.year == now.year &&
            log.logDate.month == now.month &&
            log.logDate.day == now.day) {
          doneTodayMap[log.habitId] = true;
        }
      }

      final hasLoggedExpenseToday = transactions.any((tx) {
        final loc = tx.txDate.toLocal();
        return loc.year == now.year &&
            loc.month == now.month &&
            loc.day == now.day;
      });

      final creditSettings = ref.read(creditSettingsProvider).value;
      final creditOutstanding = ref.read(totalCreditOutstandingProvider);

      notifService.syncAll(
        todos: todos,
        academicItems: academics,
        habits: habits,
        doneTodayMap: doneTodayMap,
        hasLoggedExpenseToday: hasLoggedExpenseToday,
        transactions: transactions,
        monthlyAllowance: expenseSettings?.monthlyAllowance ?? 0.0,
        settings: settings,
        creditBillDueDay: creditSettings?.billDueDay,
        creditOutstanding: creditOutstanding,
      );
    });
  };
});
