import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/supabase_config.dart';
import '../core/utils/app_log.dart';
import '../core/utils/date_utils.dart';
import 'widget_snapshot.dart';
import 'widget_sync_service.dart';

/// Top-level background callback registered with HomeWidget.
/// Runs in a headless Dart isolate when an interactive widget action is triggered.
@pragma('vm:entry-point')
Future<void> widgetBackgroundCallback(Uri? uri) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (uri == null) return;

  AppLog.d('widgetBackgroundCallback received URI: $uri');

  final isTaskAction = uri.host == 'complete-task' ||
      uri.path.contains('complete-task') ||
      uri.toString().contains('complete-task');
  final isHabitAction = uri.host == 'complete-habit' ||
      uri.path.contains('complete-habit') ||
      uri.toString().contains('complete-habit');

  final id = uri.queryParameters['id'];
  if (id == null || id.isEmpty) return;

  // 1. Optimistic snapshot update
  bool? targetNewState;
  try {
    final rawSnapshot =
        await HomeWidget.getWidgetData<String>(WidgetSyncService.keyWidgetData);
    if (rawSnapshot != null && rawSnapshot.isNotEmpty) {
      final snapshot = WidgetSnapshot.fromJsonString(rawSnapshot);

      if (isTaskAction) {
        final updatedTasks = snapshot.tasksToday.map((t) {
          if (t.id == id) {
            targetNewState = !t.done;
            return WidgetTaskItem(id: t.id, title: t.title, done: !t.done);
          }
          return t;
        }).toList();

        final doneCount = updatedTasks.where((t) => t.done).length;
        final totalCount = updatedTasks.length;
        final isUnlocked = totalCount > 0 && doneCount == totalCount;
        final remainingCount = totalCount - doneCount;

        final updatedSnapshot = WidgetSnapshot(
          schema: snapshot.schema,
          signedIn: snapshot.signedIn,
          updatedAt: DateTime.now().toIso8601String(),
          tasksToday: updatedTasks,
          tasksTotal: totalCount,
          tasksDone: doneCount,
          killIdleUnlocked: isUnlocked,
          killIdleRemaining: remainingCount,
          exams: snapshot.exams,
          assignments: snapshot.assignments,
          expense: snapshot.expense,
          habits: snapshot.habits,
          theme: snapshot.theme,
        );

        final jsonStr = updatedSnapshot.toJsonString();
        await HomeWidget.saveWidgetData<String>(
            WidgetSyncService.keyWidgetData, jsonStr);
        await HomeWidget.saveWidgetData<int>('tasks_total', totalCount);
        await HomeWidget.saveWidgetData<int>('tasks_done', doneCount);
        await HomeWidget.saveWidgetData<bool>(
            'kill_idle_unlocked', isUnlocked);

        await HomeWidget.updateWidget(
          name: 'TodayTasksWidgetProvider',
          androidName: 'TodayTasksWidgetProvider',
        );
        await HomeWidget.updateWidget(
          name: 'TaskProgressWidgetProvider',
          androidName: 'TaskProgressWidgetProvider',
        );
        await HomeWidget.updateWidget(
          name: 'KillIdleWidgetProvider',
          androidName: 'KillIdleWidgetProvider',
        );
      } else if (isHabitAction) {
        final updatedHabits = snapshot.habits.map((h) {
          if (h.id == id) {
            final newDone = !h.doneToday;
            targetNewState = newDone;
            final newStreak = newDone
                ? h.streak + 1
                : (h.streak > 0 ? h.streak - 1 : 0);
            return WidgetHabitItem(
              id: h.id,
              name: h.name,
              iconKey: h.iconKey,
              doneToday: newDone,
              streak: newStreak,
            );
          }
          return h;
        }).toList();

        final updatedSnapshot = WidgetSnapshot(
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

        final jsonStr = updatedSnapshot.toJsonString();
        await HomeWidget.saveWidgetData<String>(
            WidgetSyncService.keyWidgetData, jsonStr);

        await HomeWidget.updateWidget(
          name: 'HabitChecklistWidgetProvider',
          androidName: 'HabitChecklistWidgetProvider',
        );
        await HomeWidget.updateWidget(
          name: 'HabitStreaksWidgetProvider',
          androidName: 'HabitStreaksWidgetProvider',
        );
      }
    }
  } catch (e, stack) {
    AppLog.e('widgetBackgroundCallback: Optimistic update failed', e, stack);
  }

  // 2. Persist to Supabase if session available, or enqueue for later replay
  bool syncedWithBackend = false;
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
        if (isTaskAction && targetNewState != null) {
          await client
              .from('todos')
              .update({'is_completed': targetNewState})
              .eq('id', id);
          syncedWithBackend = true;
        } else if (isHabitAction && targetNewState != null) {
          final dateStr = AppDateUtils.formatDbDate(AppDateUtils.today());
          if (targetNewState == true) {
            await client.from('habit_logs').upsert(
              {
                'id': const Uuid().v4(),
                'user_id': user.id,
                'habit_id': id,
                'log_date': dateStr,
              },
              onConflict: 'habit_id,log_date',
              ignoreDuplicates: true,
            );
          } else {
            await client
                .from('habit_logs')
                .delete()
                .eq('habit_id', id)
                .eq('log_date', dateStr);
          }
          syncedWithBackend = true;
        }
      }
    }
  } catch (e) {
    AppLog.d('widgetBackgroundCallback: Supabase remote sync skipped: $e');
  }

  // If remote sync could not be confirmed, enqueue into shared_preferences
  if (!syncedWithBackend) {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(WidgetSyncService.keyPendingOps);
      final List<dynamic> ops =
          raw != null && raw.isNotEmpty ? jsonDecode(raw) as List<dynamic> : [];

      ops.add({
        'type': isTaskAction ? 'task' : 'habit',
        'id': id,
        'state': targetNewState,
        'timestamp': DateTime.now().toIso8601String(),
      });

      await prefs.setString(
          WidgetSyncService.keyPendingOps, jsonEncode(ops));
      AppLog.d('widgetBackgroundCallback: Enqueued operation for replay');
    } catch (e) {
      AppLog.e('widgetBackgroundCallback: Failed to enqueue pending op', e);
    }
  }
}
