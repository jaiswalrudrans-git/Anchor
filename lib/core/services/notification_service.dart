import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

import '../../models/academic_item.dart';
import '../../models/expense_transaction.dart';
import '../../models/habit.dart';
import '../../models/notification_settings.dart';
import '../../models/todo.dart';
import '../../services/widget_snapshot.dart';
import '../../services/widget_sync_service.dart';
import '../constants/supabase_config.dart';
import '../utils/app_log.dart';
import '../utils/date_utils.dart';
import 'notification_scheduler.dart';

/// Top-level background notification action handler.
/// Runs in a headless Dart isolate when the user taps Mark done or Snooze.
@pragma('vm:entry-point')
Future<void> notificationBackgroundResponseHandler(
  NotificationResponse response,
) async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.handleActionResponse(response);
}

/// Core notification service managing v2 channels, permissions, actions, and schedules on Android.
/// On Windows, Web or other platforms, all schedule/cancel/check operations are safe no-ops.
class NotificationService {
  final FlutterLocalNotificationsPlugin _notificationsPlugin;
  bool _isInitialized = false;

  static const String tasksChannelId = NotificationScheduler.channelTasks;
  static const String tasksChannelName = 'Task reminders';
  static const String tasksChannelDesc = 'Individual timed task reminders';

  static const String planChannelId = NotificationScheduler.channelPlan;
  static const String planChannelName = 'Morning plan and evening nudge';
  static const String planChannelDesc = 'Daily task summary and evening check-in';

  static const String academicChannelId = NotificationScheduler.channelAcademics;
  static const String academicChannelName = 'Exams and assignments';
  static const String academicChannelDesc = 'Exam and assignment deadline reminders';

  static const String habitChannelId = NotificationScheduler.channelHabits;
  static const String habitChannelName = 'Habit reminders';
  static const String habitChannelDesc = 'Scheduled habit check-in reminders';

  static const String expenseChannelId = NotificationScheduler.channelExpenses;
  static const String expenseChannelName = 'Expense reminders';
  static const String expenseChannelDesc = 'Daily spending log and credit bill reminders';

  static const String summaryChannelId = NotificationScheduler.channelSummary;
  static const String summaryChannelName = 'Weekly summary';
  static const String summaryChannelDesc = 'Weekly spending summary';

  static const List<String> legacyChannelIds = [
    'academics',
    'habits',
    'expenses',
    'anchor_academic_reminders',
  ];

  static const String smallIcon = 'ic_stat_anchor';
  static const String tzNamePrefKey = 'notif_tz_name';
  static const String v2MigratedPrefKey = 'notif_v2_migrated';
  static const String v2PendingHabitMigrationKey = 'notif_v2_pending_habit_migration';

  /// Deterministic 31-bit positive int notification ID from UUID (backward-compatible).
  static int notificationId(String uuid) {
    return NotificationScheduler.academicNotificationId(uuid, 0);
  }

  /// Legacy pure helper kept for existing unit tests.
  static DateTime? assignmentReminderTime(DateTime dueDate, [DateTime? now]) {
    final cleanDue = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final targetDay = cleanDue.subtract(const Duration(days: 1));
    final reminder = DateTime(targetDay.year, targetDay.month, targetDay.day, 21, 0);
    final current = now ?? DateTime.now();
    if (current.isAfter(reminder)) return null;
    return reminder;
  }

  /// Legacy pure helper kept for existing unit tests.
  static DateTime? examReminderTime(DateTime dueDate, [DateTime? now]) {
    final cleanDue = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final targetDay = cleanDue.subtract(const Duration(days: 3));
    final reminder = DateTime(targetDay.year, targetDay.month, targetDay.day, 8, 0);
    final current = now ?? DateTime.now();
    if (current.isAfter(reminder)) return null;
    return reminder;
  }

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _notificationsPlugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Whether scheduled notifications are supported on the current platform.
  bool get isSupportedPlatform => !kIsWeb && Platform.isAndroid;

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin =>
      _notificationsPlugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Initializes timezone data, v2 notification channels, and response handlers.
  Future<void> initialize({
    void Function(NotificationResponse)? onResponse,
  }) async {
    if (!isSupportedPlatform) return;
    if (_isInitialized) return;

    try {
      tz.initializeTimeZones();
      await _syncTimezone();

      try {
        const androidInit = AndroidInitializationSettings(smallIcon);
        await _notificationsPlugin.initialize(
          settings: const InitializationSettings(android: androidInit),
          onDidReceiveNotificationResponse: onResponse,
          onDidReceiveBackgroundNotificationResponse:
              notificationBackgroundResponseHandler,
        );
      } catch (iconError) {
        AppLog.d(
          'NotificationService: custom icon init failed ($iconError), falling back to app icon',
        );
        const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
        await _notificationsPlugin.initialize(
          settings: const InitializationSettings(android: androidInit),
          onDidReceiveNotificationResponse: onResponse,
          onDidReceiveBackgroundNotificationResponse:
              notificationBackgroundResponseHandler,
        );
      }

      final androidImpl = _androidPlugin;
      if (androidImpl != null) {
        // Delete legacy channels
        for (final oldId in legacyChannelIds) {
          try {
            await androidImpl.deleteNotificationChannel(channelId: oldId);
          } catch (_) {}
        }

        // Create all 6 v2 channels with high importance
        const channels = [
          AndroidNotificationChannel(
            tasksChannelId,
            tasksChannelName,
            description: tasksChannelDesc,
            importance: Importance.high,
          ),
          AndroidNotificationChannel(
            planChannelId,
            planChannelName,
            description: planChannelDesc,
            importance: Importance.high,
          ),
          AndroidNotificationChannel(
            academicChannelId,
            academicChannelName,
            description: academicChannelDesc,
            importance: Importance.high,
          ),
          AndroidNotificationChannel(
            habitChannelId,
            habitChannelName,
            description: habitChannelDesc,
            importance: Importance.high,
          ),
          AndroidNotificationChannel(
            expenseChannelId,
            expenseChannelName,
            description: expenseChannelDesc,
            importance: Importance.high,
          ),
          AndroidNotificationChannel(
            summaryChannelId,
            summaryChannelName,
            description: summaryChannelDesc,
            importance: Importance.high,
          ),
        ];

        for (final channel in channels) {
          await androidImpl.createNotificationChannel(channel);
        }
      }

      _isInitialized = true;
      AppLog.d('NotificationService: initialized v2 channels successfully');
    } catch (e) {
      AppLog.e('NotificationService initialization failed', e);
    }
  }

  /// Checks if cold start was initiated by tapping a notification.
  Future<NotificationAppLaunchDetails?> getLaunchDetails() async {
    if (!isSupportedPlatform) return null;
    try {
      return await _notificationsPlugin.getNotificationAppLaunchDetails();
    } catch (e) {
      AppLog.e('NotificationService: getLaunchDetails error', e);
      return null;
    }
  }

  /// Checks if notifications are permitted at the system level.
  Future<bool> areNotificationsEnabled() async {
    if (!isSupportedPlatform) return false;
    try {
      final enabled = await _androidPlugin?.areNotificationsEnabled();
      return enabled ?? false;
    } catch (e) {
      AppLog.e('NotificationService: areNotificationsEnabled error', e);
      return false;
    }
  }

  /// Prompts for notification permission on Android 13+.
  Future<bool> requestNotificationsPermission() async {
    if (!isSupportedPlatform) return false;
    try {
      final granted =
          await _androidPlugin?.requestNotificationsPermission() ?? false;
      return granted;
    } catch (e) {
      AppLog.e('NotificationService: requestNotificationsPermission error', e);
      return false;
    }
  }

  /// Returns whether exact notifications can be scheduled.
  Future<bool> canScheduleExactNotifications() async {
    if (!isSupportedPlatform) return false;
    try {
      final can =
          await _androidPlugin?.canScheduleExactNotifications() ?? false;
      return can;
    } catch (e) {
      AppLog.e('NotificationService: canScheduleExactNotifications error', e);
      return false;
    }
  }

  /// Opens the system "Alarms & reminders" permission screen on Android 12+.
  Future<bool> requestExactAlarmsPermission() async {
    if (!isSupportedPlatform) return false;
    try {
      final granted =
          await _androidPlugin?.requestExactAlarmsPermission() ?? false;
      return granted;
    } catch (e) {
      AppLog.e('NotificationService: requestExactAlarmsPermission error', e);
      return false;
    }
  }

  /// Opens the system notification settings for this application.
  Future<void> openNotificationSettings() async {
    if (!isSupportedPlatform) return;
    try {
      await _androidPlugin?.openAppNotificationSettings();
    } catch (e) {
      AppLog.e('NotificationService: openNotificationSettings error', e);
    }
  }

  /// Detects whether the device timezone has changed since last sync.
  Future<bool> checkTimezoneChanged() async {
    if (!isSupportedPlatform) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedTz = prefs.getString(tzNamePrefKey);
      final currentTz = await FlutterTimezone.getLocalTimezone();

      if (storedTz != currentTz.identifier) {
        AppLog.d(
          'NotificationService: timezone changed from $storedTz to ${currentTz.identifier}',
        );
        await _syncTimezone();
        return true;
      }
      return false;
    } catch (e) {
      AppLog.e('NotificationService: checkTimezoneChanged error', e);
      return false;
    }
  }

  Future<void> _syncTimezone() async {
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(tzNamePrefKey, timezoneInfo.identifier);
    } catch (e) {
      AppLog.d('NotificationService: local timezone sync fallback: $e');
    }
  }

  /// Displays an immediate test notification on the specified channel (defaults to tasks_v2).
  Future<void> showTestNotification({
    String channelId = tasksChannelId,
    String? title,
    String? body,
    String payload = 'anchor://home',
    int id = NotificationScheduler.testNotificationId,
  }) async {
    if (!isSupportedPlatform) return;
    await initialize();

    final channelMeta = _channelMeta(channelId);
    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelMeta.name,
      channelDescription: channelMeta.desc,
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
      icon: smallIcon,
    );
    final details = NotificationDetails(android: androidDetails);

    try {
      await _notificationsPlugin.show(
        id: id,
        title: title ?? 'Test Notification',
        body: body ?? 'Anchor reminders are configured and working properly.',
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      if (e.toString().contains('invalid_icon')) {
        final fallbackDetails = NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelMeta.name,
            channelDescription: channelMeta.desc,
            importance: Importance.high,
            priority: Priority.high,
            visibility: NotificationVisibility.public,
            icon: '@mipmap/ic_launcher',
          ),
        );
        await _notificationsPlugin.show(
          id: id,
          title: title ?? 'Test Notification',
          body: body ?? 'Anchor reminders are configured and working properly.',
          notificationDetails: fallbackDetails,
          payload: payload,
        );
        return;
      }
      AppLog.e('NotificationService: showTestNotification error', e);
      rethrow;
    }
  }

  /// Rebuilds all scheduled notifications idempotently under the 400-alarm budget.
  Future<void> syncAll({
    List<Todo> todos = const [],
    required List<AcademicItem> academicItems,
    required List<Habit> habits,
    required Map<String, bool> doneTodayMap,
    required bool hasLoggedExpenseToday,
    List<ExpenseTransaction> transactions = const [],
    double monthlyAllowance = 0.0,
    required NotificationSettings settings,
    int? creditBillDueDay,
    double creditOutstanding = 0.0,
  }) async {
    if (!isSupportedPlatform) return;
    await initialize();

    try {
      final now = DateTime.now();

      // Cancel all non-snooze scheduled notifications before rebuilding cleanly
      final pending = await _notificationsPlugin.pendingNotificationRequests();
      for (final p in pending) {
        if (p.id < NotificationScheduler.snoozeIdBase ||
            p.id >= NotificationScheduler.testNotificationId - 100) {
          await _notificationsPlugin.cancel(id: p.id);
        }
      }

      // Cancel snoozes for items that are now completed or deleted
      for (final todo in todos) {
        if (todo.isCompleted) {
          await _notificationsPlugin.cancel(
            id: NotificationScheduler.snoozeNotificationId('task:${todo.id}'),
          );
        }
      }
      for (final entry in doneTodayMap.entries) {
        if (entry.value) {
          await _notificationsPlugin.cancel(
            id: NotificationScheduler.snoozeNotificationId('habit:${entry.key}'),
          );
        }
      }
      if (hasLoggedExpenseToday) {
        await _notificationsPlugin.cancel(
          id: NotificationScheduler.snoozeNotificationId('expense:daily'),
        );
      }

      // Gather all candidate notices
      final candidates = <ScheduledNotice>[
        ...NotificationScheduler.calculateTaskReminders(
          todos: todos,
          settings: settings,
          now: now,
        ),
        ...NotificationScheduler.calculateDailyPlanReminders(
          todos: todos,
          settings: settings,
          now: now,
        ),
        for (final item in academicItems)
          ...NotificationScheduler.calculateAcademicReminders(
            item: item,
            settings: settings,
            now: now,
          ),
        ...NotificationScheduler.calculateHabitReminders(
          habits: habits,
          doneTodayMap: doneTodayMap,
          settings: settings,
          now: now,
        ),
        ...NotificationScheduler.calculateExpenseReminders(
          settings: settings,
          hasLoggedToday: hasLoggedExpenseToday,
          transactions: transactions,
          monthlyAllowance: monthlyAllowance,
          now: now,
        ),
        ...NotificationScheduler.calculateCreditBillReminders(
          settings: settings,
          billDueDay: creditBillDueDay,
          outstanding: creditOutstanding,
          now: now,
        ),
      ];

      final budgeted = NotificationBudget.apply(candidates, now: now);
      final canExact = await canScheduleExactNotifications();
      final scheduleMode = canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      for (final notice in budgeted.scheduled) {
        await _scheduleNotice(notice, scheduleMode);
      }
    } catch (e) {
      AppLog.e('NotificationService: syncAll error', e);
    }
  }

  Future<void> _scheduleNotice(
    ScheduledNotice notice,
    AndroidScheduleMode scheduleMode,
  ) async {
    final scheduledDate = tz.TZDateTime.from(notice.scheduledDate, tz.local);
    final meta = _channelMeta(notice.channelId);
    final actions = _actionsForCategory(notice.actionCategory);
    final enrichedPayload = _buildEnrichedPayload(notice);

    final androidDetails = AndroidNotificationDetails(
      notice.channelId,
      meta.name,
      channelDescription: meta.desc,
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
      icon: smallIcon,
      groupKey: notice.groupKey,
      actions: actions,
      styleInformation: (notice.lines != null && notice.lines!.length > 1)
          ? InboxStyleInformation(
              notice.lines!,
              contentTitle: notice.title,
              summaryText: notice.summaryText,
            )
          : null,
    );
    final details = NotificationDetails(android: androidDetails);

    try {
      await _notificationsPlugin.zonedSchedule(
        id: notice.id,
        title: notice.title,
        body: notice.body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: scheduleMode,
        payload: enrichedPayload,
      );
    } catch (e) {
      try {
        await _notificationsPlugin.zonedSchedule(
          id: notice.id,
          title: notice.title,
          body: notice.body,
          scheduledDate: scheduledDate,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: enrichedPayload,
        );
      } catch (inner) {
        AppLog.e(
          'NotificationService: failed to schedule notice ${notice.id}',
          inner,
        );
      }
    }
  }

  static List<AndroidNotificationAction>? _actionsForCategory(
    NoticeActionCategory category,
  ) {
    switch (category) {
      case NoticeActionCategory.task:
      case NoticeActionCategory.habit:
        return [
          const AndroidNotificationAction(
            'mark_done',
            'Mark done',
            cancelNotification: true,
          ),
          _snoozeAction(),
        ];
      case NoticeActionCategory.expenseDaily:
        return [
          const AndroidNotificationAction(
            'log_expense',
            'Log expense',
            showsUserInterface: true,
            cancelNotification: true,
          ),
          _snoozeAction(),
        ];
      case NoticeActionCategory.emptyPlan:
        return [
          const AndroidNotificationAction(
            'add_task',
            'Add task',
            showsUserInterface: true,
            cancelNotification: true,
          ),
        ];
      case NoticeActionCategory.none:
        return null;
    }
  }

  static AndroidNotificationAction _snoozeAction() {
    return const AndroidNotificationAction(
      'snooze',
      'Snooze',
      cancelNotification: true,
      inputs: [
        AndroidNotificationActionInput(
          choices: ['10 min', '15 min', '30 min', '1 hour'],
          allowFreeFormInput: true,
          label: 'Snooze for...',
        ),
      ],
    );
  }

  static String _buildEnrichedPayload(ScheduledNotice notice) {
    final baseUri = Uri.parse(notice.payload);
    final params = Map<String, String>.from(baseUri.queryParameters);
    params['cat'] = notice.actionCategory.name;
    params['ch'] = notice.channelId;
    params['t'] = notice.title;
    params['b'] = notice.body;
    if (notice.itemId != null) {
      params['id'] = notice.itemId!;
    }
    return baseUri.replace(queryParameters: params).toString();
  }

  /// Handles notification actions (`mark_done`, `snooze`) in foreground or background isolate.
  static Future<void> handleActionResponse(NotificationResponse response) async {
    final actionId = response.actionId;
    if (actionId == null || actionId.isEmpty) return;
    if (actionId != 'mark_done' && actionId != 'snooze') return;

    final payloadStr = response.payload;
    if (payloadStr == null || payloadStr.isEmpty) return;

    final uri = Uri.tryParse(payloadStr);
    if (uri == null) return;

    final catName = uri.queryParameters['cat'];
    final itemId = uri.queryParameters['id'];
    final channelId = uri.queryParameters['ch'] ?? tasksChannelId;
    final title = uri.queryParameters['t'] ?? 'Reminder';
    final body = uri.queryParameters['b'] ?? '';

    final service = NotificationService();
    await service.initialize();

    if (actionId == 'snooze') {
      final parsed = NotificationScheduler.parseSnoozeDuration(response.input);
      final duration = parsed ?? const Duration(minutes: 10);
      final effectiveBody = parsed == null
          ? "Couldn't read that, snoozed 10 min"
          : body;

      final key = itemId != null
          ? '${catName ?? 'item'}:$itemId'
          : (catName == NoticeActionCategory.expenseDaily.name
                ? 'expense:daily'
                : payloadStr);
      final snoozeId = NotificationScheduler.snoozeNotificationId(key);
      final category = NoticeActionCategory.values.firstWhere(
        (c) => c.name == catName,
        orElse: () => NoticeActionCategory.none,
      );

      final notice = ScheduledNotice(
        id: snoozeId,
        channelId: channelId,
        scheduledDate: DateTime.now().add(duration),
        title: title,
        body: effectiveBody,
        payload: '${uri.scheme}://${uri.host}',
        actionCategory: category,
        itemId: itemId,
        exact: true,
      );

      final canExact = await service.canScheduleExactNotifications();
      await service._scheduleNotice(
        notice,
        canExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );

      if (parsed == null && response.id != null) {
        final meta = _channelMeta(channelId);
        await service._notificationsPlugin.show(
          id: response.id!,
          title: title,
          body: "Couldn't read that, snoozed 10 min",
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              meta.name,
              channelDescription: meta.desc,
              importance: Importance.high,
              priority: Priority.high,
              visibility: NotificationVisibility.public,
              icon: smallIcon,
            ),
          ),
          payload: payloadStr,
        );
      }
      return;
    }

    if (actionId == 'mark_done' && itemId != null && itemId.isNotEmpty) {
      final isTask = catName == NoticeActionCategory.task.name;
      final isHabit = catName == NoticeActionCategory.habit.name;

      // Cancel snooze and today's remaining habit notifications if habit
      await service._notificationsPlugin.cancel(
        id: NotificationScheduler.snoozeNotificationId(
          '${isTask ? 'task' : 'habit'}:$itemId',
        ),
      );
      if (isHabit) {
        for (int idx = 0; idx < 6; idx++) {
          await service._notificationsPlugin.cancel(
            id: NotificationScheduler.habitNotificationId(itemId, 0, idx),
          );
        }
      }

      // Optimistic HomeWidget snapshot update
      await _optimisticUpdateWidgetSnapshot(
        itemId: itemId,
        isTask: isTask,
        isHabit: isHabit,
      );

      // Persist to Supabase or enqueue offline op
      bool synced = false;
      try {
        if (!Supabase.instance.isInitialized && SupabaseConfig.isConfigured) {
          await Supabase.initialize(
            url: SupabaseConfig.url,
            anonKey: SupabaseConfig.anonKey, // ignore: deprecated_member_use
          );
        }
        if (Supabase.instance.isInitialized) {
          final client = Supabase.instance.client;
          final session = client.auth.currentSession;
          final user = client.auth.currentUser;
          if (session != null && user != null) {
            if (isTask) {
              await client
                  .from('todos')
                  .update({'is_completed': true})
                  .eq('id', itemId);
              synced = true;
            } else if (isHabit) {
              final dateStr = AppDateUtils.formatDbDate(AppDateUtils.today());
              await client.from('habit_logs').upsert(
                {
                  'id': const Uuid().v4(),
                  'user_id': user.id,
                  'habit_id': itemId,
                  'log_date': dateStr,
                },
                onConflict: 'habit_id,log_date',
                ignoreDuplicates: true,
              );
              synced = true;
            }
          }
        }
      } catch (e) {
        AppLog.e('NotificationService: background mark_done Supabase failed', e);
      }

      if (!synced) {
        try {
          final prefs = await SharedPreferences.getInstance();
          final rawQueue =
              prefs.getString(WidgetSyncService.keyPendingOps) ?? '[]';
          final list = (jsonDecode(rawQueue) as List).cast<dynamic>();
          list.add({
            'type': isTask ? 'task' : 'habit',
            'id': itemId,
            'newState': true,
            'date': AppDateUtils.formatDbDate(AppDateUtils.today()),
            'timestamp': DateTime.now().toIso8601String(),
          });
          await prefs.setString(
            WidgetSyncService.keyPendingOps,
            jsonEncode(list),
          );
        } catch (e) {
          AppLog.e('NotificationService: failed to queue offline mark_done', e);
        }
      }
    }
  }

  static Future<void> _optimisticUpdateWidgetSnapshot({
    required String itemId,
    required bool isTask,
    required bool isHabit,
  }) async {
    try {
      final raw = await HomeWidget.getWidgetData<String>(
        WidgetSyncService.keyWidgetData,
      );
      if (raw == null || raw.isEmpty) return;
      final snapshot = WidgetSnapshot.fromJsonString(raw);

      if (isTask) {
        final updatedTasks = snapshot.tasksToday
            .map(
              (t) => t.id == itemId
                  ? WidgetTaskItem(id: t.id, title: t.title, done: true)
                  : t,
            )
            .toList();
        final doneCount = updatedTasks.where((t) => t.done).length;
        final totalCount = updatedTasks.length;
        final isUnlocked = totalCount > 0 && doneCount == totalCount;
        final updated = WidgetSnapshot(
          schema: snapshot.schema,
          signedIn: snapshot.signedIn,
          updatedAt: DateTime.now().toIso8601String(),
          tasksToday: updatedTasks,
          tasksTotal: totalCount,
          tasksDone: doneCount,
          killIdleUnlocked: isUnlocked,
          killIdleRemaining: totalCount - doneCount,
          exams: snapshot.exams,
          assignments: snapshot.assignments,
          expense: snapshot.expense,
          habits: snapshot.habits,
          theme: snapshot.theme,
        );
        await HomeWidget.saveWidgetData<String>(
          WidgetSyncService.keyWidgetData,
          updated.toJsonString(),
        );
        await HomeWidget.updateWidget(
          name: 'TodayTasksWidgetProvider',
          androidName: 'TodayTasksWidgetProvider',
        );
      } else if (isHabit) {
        final updatedHabits = snapshot.habits
            .map(
              (h) => h.id == itemId
                  ? WidgetHabitItem(
                      id: h.id,
                      name: h.name,
                      iconKey: h.iconKey,
                      doneToday: true,
                      streak: h.doneToday ? h.streak : h.streak + 1,
                    )
                  : h,
            )
            .toList();
        final updated = WidgetSnapshot(
          schema: snapshot.schema,
          signedIn: snapshot.signedIn,
          updatedAt: DateTime.now().toIso8601String(),
          tasksToday: snapshot.tasksToday,
          tasksTotal: snapshot.tasksTotal,
          tasksDone: snapshot.tasksDone,
          killIdleUnlocked: snapshot.killIdleUnlocked,
          killIdleRemaining: snapshot.killIdleRemaining,
          exams: snapshot.exams,
          assignments: snapshot.assignments,
          expense: snapshot.expense,
          habits: updatedHabits,
          theme: snapshot.theme,
        );
        await HomeWidget.saveWidgetData<String>(
          WidgetSyncService.keyWidgetData,
          updated.toJsonString(),
        );
        await HomeWidget.updateWidget(
          name: 'HabitChecklistWidgetProvider',
          androidName: 'HabitChecklistWidgetProvider',
        );
      }
    } catch (e) {
      AppLog.e('NotificationService: widget snapshot update error', e);
    }
  }

  /// Legacy helpers kept for backward compatibility.
  Future<void> cancelForAcademicItem(String itemId) async {
    if (!isSupportedPlatform) return;
    try {
      await initialize();
      for (int slot = 0; slot <= 5; slot++) {
        await _notificationsPlugin.cancel(
          id: NotificationScheduler.academicNotificationId(itemId, slot),
        );
      }
    } catch (e) {
      AppLog.e('NotificationService: cancelForAcademicItem error', e);
    }
  }

  Future<void> cancelReminder(String itemId) => cancelForAcademicItem(itemId);

  Future<void> cancelForHabit(String habitId) async {
    if (!isSupportedPlatform) return;
    try {
      await initialize();
      for (int d = 0; d < 7; d++) {
        for (int idx = 0; idx < 6; idx++) {
          await _notificationsPlugin.cancel(
            id: NotificationScheduler.habitNotificationId(habitId, d, idx),
          );
        }
      }
    } catch (e) {
      AppLog.e('NotificationService: cancelForHabit error', e);
    }
  }

  /// Clears all scheduled notifications (e.g. on user sign out).
  Future<void> cancelAll() async {
    if (!isSupportedPlatform) return;
    try {
      await initialize();
      await _notificationsPlugin.cancelAll();
      AppLog.d('NotificationService: cancelAll completed');
    } catch (e) {
      AppLog.e('NotificationService: cancelAll error', e);
    }
  }

  /// Retrieves list of currently pending notifications for debug diagnostics.
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    if (!isSupportedPlatform) return const [];
    try {
      await initialize();
      return await _notificationsPlugin.pendingNotificationRequests();
    } catch (e) {
      AppLog.e('NotificationService: getPendingNotifications error', e);
      return const [];
    }
  }

  static ({String name, String desc}) _channelMeta(String channelId) {
    switch (channelId) {
      case tasksChannelId:
        return (name: tasksChannelName, desc: tasksChannelDesc);
      case planChannelId:
        return (name: planChannelName, desc: planChannelDesc);
      case academicChannelId:
        return (name: academicChannelName, desc: academicChannelDesc);
      case habitChannelId:
        return (name: habitChannelName, desc: habitChannelDesc);
      case expenseChannelId:
        return (name: expenseChannelName, desc: expenseChannelDesc);
      case summaryChannelId:
        return (name: summaryChannelName, desc: summaryChannelDesc);
      default:
        return (name: tasksChannelName, desc: tasksChannelDesc);
    }
  }
}

/// Provider for the singleton [NotificationService].
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});
