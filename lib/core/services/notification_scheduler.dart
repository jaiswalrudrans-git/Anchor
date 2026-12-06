import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/academic_item.dart';
import '../../models/expense_transaction.dart';
import '../../models/habit.dart';
import '../../models/notification_settings.dart';
import '../../models/todo.dart';
import '../utils/app_log.dart';
import '../utils/credit_math.dart';
import '../utils/date_utils.dart';

/// Action categories attached to scheduled notifications.
enum NoticeActionCategory {
  none,
  task,
  habit,
  expenseDaily,
  emptyPlan,
}

/// Unified scheduled notification item produced by [NotificationScheduler].
class ScheduledNotice {
  final int id;
  final String channelId;
  final DateTime scheduledDate;
  final String title;
  final String body;
  final List<String>? lines;
  final String? summaryText;
  final String payload;
  final String? groupKey;
  final NoticeActionCategory actionCategory;
  final String? itemId;
  final bool exact;

  const ScheduledNotice({
    required this.id,
    required this.channelId,
    required this.scheduledDate,
    required this.title,
    required this.body,
    this.lines,
    this.summaryText,
    required this.payload,
    this.groupKey,
    this.actionCategory = NoticeActionCategory.none,
    this.itemId,
    this.exact = false,
  });
}

/// Result of applying [NotificationBudget].
class BudgetedSchedule {
  final List<ScheduledNotice> scheduled;
  final List<ScheduledNotice> dropped;

  const BudgetedSchedule({
    required this.scheduled,
    required this.dropped,
  });
}

/// Enforces Android's pending alarm budget (cap = 400).
/// Always keeps today and tomorrow completely, then adds later days nearest-first.
class NotificationBudget {
  static const int defaultCap = 400;

  static BudgetedSchedule apply(
    List<ScheduledNotice> candidates, {
    DateTime? now,
    int cap = defaultCap,
  }) {
    if (candidates.isEmpty) {
      return const BudgetedSchedule(scheduled: [], dropped: []);
    }

    final current = now ?? DateTime.now();
    final tomorrowEnd = AppDateUtils.dateOnly(current)
        .add(const Duration(days: 2)); // exclusive upper bound for tomorrow

    final priority = <ScheduledNotice>[];
    final later = <ScheduledNotice>[];

    for (final notice in candidates) {
      if (notice.scheduledDate.isBefore(tomorrowEnd)) {
        priority.add(notice);
      } else {
        later.add(notice);
      }
    }

    priority.sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));
    later.sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));

    final remainingSlots = (cap - priority.length).clamp(0, cap);
    final keptLater = later.take(remainingSlots).toList();
    final dropped = later.skip(remainingSlots).toList();

    if (dropped.isNotEmpty) {
      AppLog.d(
        'NotificationBudget: kept ${priority.length} priority + ${keptLater.length} later; dropped ${dropped.length} beyond cap $cap',
      );
    }

    return BudgetedSchedule(
      scheduled: [...priority, ...keptLater],
      dropped: dropped,
    );
  }
}

/// Pure functions for deterministic notification IDs, snooze parsing, and schedule calculations.
class NotificationScheduler {
  static const String channelTasks = 'tasks_v2';
  static const String channelPlan = 'plan_v2';
  static const String channelAcademics = 'academics_v2';
  static const String channelHabits = 'habits_v2';
  static const String channelExpenses = 'expenses_v2';
  static const String channelSummary = 'summary_v2';

  static const String habitsGroupKey = 'anchor_habits_group';

  static const int academicIdBase = 100000000;
  static const int habitIdBase = 200000000;
  static const int expenseIdBase = 300000000;
  static const int taskIdBase = 400000000;
  static const int planIdBase = 500000000;
  static const int snoozeIdBase = 600000000;
  static const int testNotificationId = 999999999;

  /// FNV-1a 32-bit positive hash capped to a 9,000,000 space.
  static int hashString(String input) {
    var hash = 0x811c9dc5;
    for (var i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.abs() % 9000000;
  }

  /// Stable ID for an academic item reminder slot (100,000,000 - 189,999,999).
  /// slotIndex: 0 = morningOf, 1 = dayBefore, 4 = overdue, 5 = extra remindAt.
  static int academicNotificationId(String uuid, int slotIndex) {
    return academicIdBase + (hashString(uuid) * 10) + (slotIndex % 10);
  }

  /// Stable ID for a habit reminder in the 7-day window (200,000,000 - 289,999,999).
  /// dayOffset: 0..6, reminderIndex: 0..5.
  static int habitNotificationId(String uuid, int dayOffset, int reminderIndex) {
    final h = hashString(uuid) % 900000;
    return habitIdBase + (h * 100) + ((dayOffset % 10) * 10) + (reminderIndex % 10);
  }

  /// Stable ID for daily expense reminder in the 7-day window (300,000,000 - 300,000,006).
  static int expenseDailyNotificationId(int dayOffset) {
    return expenseIdBase + (dayOffset % 10);
  }

  /// Stable ID for Credit bill due reminder (300,000,010 - 300,000,011).
  static int creditBillTwoDaysBeforeId() => expenseIdBase + 10;
  static int creditBillDueDayId() => expenseIdBase + 11;

  /// Stable ID for weekly spending summary in the 7-day window (300,000,020 - 300,000,026).
  static int weeklySummaryNotificationId(int dayOffset) {
    return expenseIdBase + 20 + (dayOffset % 10);
  }

  /// Stable ID for a timed task reminder (400,000,000 - 489,999,999).
  static int taskNotificationId(String uuid) {
    return taskIdBase + (hashString(uuid) * 10);
  }

  /// Stable ID for morning plan / evening nudge by date (500,000,000 - 500,999,999).
  static int planNotificationId(DateTime date, {required bool isEvening}) {
    final days = AppDateUtils.dateOnly(date)
            .difference(DateTime(2020, 1, 1))
            .inDays
            .abs() %
        400000;
    return planIdBase + (days * 2) + (isEvening ? 1 : 0);
  }

  /// Stable ID for a snoozed notification (600,000,000 - 689,999,999).
  static int snoozeNotificationId(String key) {
    return snoozeIdBase + (hashString(key) * 10);
  }

  /// Computes evenly spaced habit reminder times rounded to the nearest 5 minutes.
  /// Returns null if [repeatCount] > 1 and [until] is null, not after [start],
  /// or spacing between consecutive reminders is < 30 minutes.
  static List<TimeOfDay>? computeHabitReminderTimes({
    required TimeOfDay start,
    required int repeatCount,
    TimeOfDay? until,
  }) {
    if (repeatCount <= 1) {
      return [start];
    }
    if (repeatCount > 6 || until == null) {
      return null;
    }

    final startMin = start.hour * 60 + start.minute;
    final untilMin = until.hour * 60 + until.minute;
    final span = untilMin - startMin;

    if (span <= 0) return null;
    if (span < (repeatCount - 1) * 30) return null;

    final step = span / (repeatCount - 1);
    final times = <TimeOfDay>[];
    for (int i = 0; i < repeatCount; i++) {
      final raw = startMin + (i * step);
      final rounded = ((raw / 5.0).round() * 5).clamp(0, 1439);
      times.add(TimeOfDay(hour: rounded ~/ 60, minute: rounded % 60));
    }
    return times;
  }

  /// Parses free-text or chip snooze input into a [Duration] (1 min .. 12 hours).
  /// Examples: "10 min", "1 hour", "45", "45m", "2h", "1.5h", "1h30", "90 minutes".
  /// Returns null when unparseable or out of [1 min, 12 hours].
  static Duration? parseSnoozeDuration(String? input) {
    if (input == null) return null;
    final raw = input.trim().toLowerCase();
    if (raw.isEmpty) return null;

    int? totalMinutes;

    // 1. Combined hours + minutes: e.g. "1h30", "1h 30m", "1 hr 30 min"
    final hmMatch = RegExp(
      r'^(\d+)\s*(?:h|hr|hrs|hour|hours)\s*(\d+)\s*(?:m|min|mins|minute|minutes)?$',
    ).firstMatch(raw);
    if (hmMatch != null) {
      final h = int.tryParse(hmMatch.group(1)!);
      final m = int.tryParse(hmMatch.group(2)!);
      if (h != null && m != null && m < 60) {
        totalMinutes = h * 60 + m;
      }
    }

    // 2. Hours only (supports decimals like 1.5h)
    if (totalMinutes == null) {
      final hMatch = RegExp(
        r'^(\d+(?:\.\d+)?)\s*(?:h|hr|hrs|hour|hours)$',
      ).firstMatch(raw);
      if (hMatch != null) {
        final h = double.tryParse(hMatch.group(1)!);
        if (h != null) {
          totalMinutes = (h * 60).round();
        }
      }
    }

    // 3. Minutes only or bare integer
    if (totalMinutes == null) {
      final mMatch = RegExp(
        r'^(\d+)\s*(?:m|min|mins|minute|minutes)?$',
      ).firstMatch(raw);
      if (mMatch != null) {
        totalMinutes = int.tryParse(mMatch.group(1)!);
      }
    }

    if (totalMinutes == null || totalMinutes < 1 || totalMinutes > 720) {
      return null;
    }
    return Duration(minutes: totalMinutes);
  }

  /// Timed individual task reminders up to 30 days ahead.
  static List<ScheduledNotice> calculateTaskReminders({
    required List<Todo> todos,
    required NotificationSettings settings,
    DateTime? now,
  }) {
    if (!settings.timedTaskRemindersEnabled) return const [];
    final currentTime = now ?? DateTime.now();
    final maxDate = AppDateUtils.dateOnly(currentTime).add(const Duration(days: 30));
    final notices = <ScheduledNotice>[];

    for (final todo in todos) {
      if (todo.isCompleted) continue;
      final time = todo.remindTimeOfDay;
      if (time == null) continue;

      final day = AppDateUtils.dateOnly(todo.scheduledDate);
      if (day.isAfter(maxDate)) continue;

      final scheduledDate = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      );
      if (!scheduledDate.isAfter(currentTime)) continue;

      notices.add(
        ScheduledNotice(
          id: taskNotificationId(todo.id),
          channelId: channelTasks,
          scheduledDate: scheduledDate,
          title: todo.title,
          body: 'Reminder',
          payload: 'anchor://home',
          actionCategory: NoticeActionCategory.task,
          itemId: todo.id,
          exact: true,
        ),
      );
    }

    return notices;
  }

  /// Morning notification (rollover + plan + empty nudge) and evening nudge over a 7-day rolling window.
  static List<ScheduledNotice> calculateDailyPlanReminders({
    required List<Todo> todos,
    required NotificationSettings settings,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    final today = AppDateUtils.dateOnly(currentTime);
    final notices = <ScheduledNotice>[];
    final incomplete = todos.where((t) => !t.isCompleted).toList();

    for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
      final day = today.add(Duration(days: dayOffset));

      // Rolled-over vs planned tasks for `day`
      final rolledOver = <Todo>[];
      final plannedForDay = <Todo>[];

      for (final todo in incomplete) {
        final d = AppDateUtils.dateOnly(todo.scheduledDate);
        if (dayOffset == 0) {
          if (d.isBefore(today) || (d == today && todo.rolloverCount > 0)) {
            rolledOver.add(todo);
          } else if (d == today) {
            plannedForDay.add(todo);
          }
        } else {
          if (d.isBefore(day)) {
            rolledOver.add(todo);
          } else if (d == day) {
            plannedForDay.add(todo);
          }
        }
      }

      // 1. Morning notification
      if (settings.rolloverAlertEnabled || settings.morningPlanEnabled) {
        final mTime = settings.morningTimeOfDay;
        final morningDt = DateTime(day.year, day.month, day.day, mTime.hour, mTime.minute);

        if (morningDt.isAfter(currentTime)) {
          final totalForDay = rolledOver.length + plannedForDay.length;

          if (settings.rolloverAlertEnabled && rolledOver.isNotEmpty) {
            final n = rolledOver.length;
            final title =
                '$n ${n == 1 ? 'task' : 'tasks'} rolled over from yesterday';
            final lines = rolledOver.take(5).map((t) => t.title).toList();
            if (n > 5) {
              lines.add('+${n - 5} more');
            }
            if (settings.morningPlanEnabled) {
              lines.add(
                'Today: $totalForDay ${totalForDay == 1 ? 'task' : 'tasks'}',
              );
            }
            final body = settings.morningPlanEnabled
                ? '${rolledOver.take(2).map((t) => t.title).join(', ')} · Today: $totalForDay ${totalForDay == 1 ? 'task' : 'tasks'}'
                : rolledOver.take(3).map((t) => t.title).join(', ');

            notices.add(
              ScheduledNotice(
                id: planNotificationId(day, isEvening: false),
                channelId: channelPlan,
                scheduledDate: morningDt,
                title: title,
                body: body,
                lines: lines,
                summaryText: settings.morningPlanEnabled
                    ? 'Today: $totalForDay ${totalForDay == 1 ? 'task' : 'tasks'}'
                    : null,
                payload: 'anchor://home',
              ),
            );
          } else if (settings.morningPlanEnabled) {
            final allForDay = [...rolledOver, ...plannedForDay];
            if (allForDay.isNotEmpty) {
              final count = allForDay.length;
              final title = 'Today: $count ${count == 1 ? 'task' : 'tasks'}';
              final lines = allForDay.take(3).map((t) => t.title).toList();
              notices.add(
                ScheduledNotice(
                  id: planNotificationId(day, isEvening: false),
                  channelId: channelPlan,
                  scheduledDate: morningDt,
                  title: title,
                  body: lines.join(', '),
                  lines: lines,
                  payload: 'anchor://home',
                ),
              );
            } else {
              notices.add(
                ScheduledNotice(
                  id: planNotificationId(day, isEvening: false),
                  channelId: channelPlan,
                  scheduledDate: morningDt,
                  title: 'Plan your day',
                  body: 'Add your first task for today.',
                  payload: 'anchor://quickadd?type=task',
                  actionCategory: NoticeActionCategory.emptyPlan,
                ),
              );
            }
          }
        }
      }

      // 2. Evening nudge
      if (settings.eveningNudgeEnabled) {
        final eTime = settings.eveningTimeOfDay;
        final eveningDt = DateTime(day.year, day.month, day.day, eTime.hour, eTime.minute);
        if (eveningDt.isAfter(currentTime)) {
          final remaining = [...rolledOver, ...plannedForDay];
          if (remaining.isNotEmpty) {
            final count = remaining.length;
            final lines = remaining.take(3).map((t) => t.title).toList();
            notices.add(
              ScheduledNotice(
                id: planNotificationId(day, isEvening: true),
                channelId: channelPlan,
                scheduledDate: eveningDt,
                title: '$count ${count == 1 ? 'task' : 'tasks'} left today',
                body: lines.join(', '),
                lines: lines,
                payload: 'anchor://home',
              ),
            );
          }
        }
      }
    }

    return notices;
  }

  /// Academic reminders up to 30 days ahead.
  /// Exams: fixed day-before 8:00 PM & morning-of 8:00 AM.
  /// Assignments: fixed day-before 8:00 PM + optional extra `remindAt` + optional overdue nudge.
  static List<ScheduledNotice> calculateAcademicReminders({
    required AcademicItem item,
    required NotificationSettings settings,
    DateTime? now,
  }) {
    if (item.isCompleted) return const [];

    final isExam = item.itemType == 'exam';
    if (isExam && !settings.examRemindersEnabled) return const [];
    if (!isExam && !settings.assignmentRemindersEnabled) return const [];

    final currentTime = now ?? DateTime.now();
    final maxDate = AppDateUtils.dateOnly(currentTime).add(const Duration(days: 30));
    final cleanDue = AppDateUtils.dateOnly(item.dueDate);
    final notices = <ScheduledNotice>[];

    // Day before at 8:00 PM (exams and assignments)
    final dayBefore = cleanDue.subtract(const Duration(days: 1));
    final dayBeforeDt = DateTime(dayBefore.year, dayBefore.month, dayBefore.day, 20, 0);
    if (dayBeforeDt.isAfter(currentTime) && !dayBefore.isAfter(maxDate)) {
      notices.add(
        ScheduledNotice(
          id: academicNotificationId(item.id, 1),
          channelId: channelAcademics,
          scheduledDate: dayBeforeDt,
          title: isExam
              ? 'Exam tomorrow: ${item.title}'
              : 'Assignment due tomorrow: ${item.title}',
          body: isExam
              ? 'Final prep tonight keeps you calm tomorrow.'
              : 'Wrap up final touches tonight.',
          payload: 'anchor://academics',
        ),
      );
    }

    // Morning of at 8:00 AM (exams only)
    if (isExam) {
      final morningDt = DateTime(cleanDue.year, cleanDue.month, cleanDue.day, 8, 0);
      if (morningDt.isAfter(currentTime) && !cleanDue.isAfter(maxDate)) {
        notices.add(
          ScheduledNotice(
            id: academicNotificationId(item.id, 0),
            channelId: channelAcademics,
            scheduledDate: morningDt,
            title: 'Exam today: ${item.title}',
            body: 'Good luck on your exam today!',
            payload: 'anchor://academics',
          ),
        );
      }
    }

    // Optional extra reminder on assignments (slot 5)
    if (!isExam && item.remindAt != null) {
      final extra = item.remindAt!.toLocal();
      final extraDay = AppDateUtils.dateOnly(extra);
      if (extra.isAfter(currentTime) && !extraDay.isAfter(maxDate)) {
        final dueLabel = DateFormat('EEE d MMM').format(item.dueDate);
        notices.add(
          ScheduledNotice(
            id: academicNotificationId(item.id, 5),
            channelId: channelAcademics,
            scheduledDate: extra,
            title: 'Reminder: ${item.title}, due $dueLabel',
            body: 'Assignment reminder',
            payload: 'anchor://academics',
            exact: true,
          ),
        );
      }
    }

    // Overdue assignment nudge (1 day after dueDate at 8:00 AM)
    if (!isExam && settings.overdueAssignmentNudge) {
      final overdueDate = cleanDue.add(const Duration(days: 1));
      final overdueDt = DateTime(overdueDate.year, overdueDate.month, overdueDate.day, 8, 0);
      if (overdueDt.isAfter(currentTime) && !overdueDate.isAfter(maxDate)) {
        notices.add(
          ScheduledNotice(
            id: academicNotificationId(item.id, 4),
            channelId: channelAcademics,
            scheduledDate: overdueDt,
            title: 'Assignment overdue: ${item.title}',
            body: 'Catch up and submit as soon as possible.',
            payload: 'anchor://academics',
          ),
        );
      }
    }

    return notices;
  }

  /// Individual habit reminders over a 7-day rolling window, bundled under [habitsGroupKey].
  static List<ScheduledNotice> calculateHabitReminders({
    required List<Habit> habits,
    required Map<String, bool> doneTodayMap,
    required NotificationSettings settings,
    DateTime? now,
  }) {
    if (!settings.habitRemindersEnabled || habits.isEmpty) return const [];

    final currentTime = now ?? DateTime.now();
    final today = AppDateUtils.dateOnly(currentTime);
    final notices = <ScheduledNotice>[];

    for (final habit in habits) {
      if (!habit.reminderEnabled) continue;

      final times = computeHabitReminderTimes(
            start: habit.effectiveReminderTime,
            repeatCount: habit.reminderRepeatCount,
            until: habit.reminderUntilTime,
          ) ??
          [habit.effectiveReminderTime];

      for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
        final day = today.add(Duration(days: dayOffset));
        if (!habit.isScheduledOnDate(day)) continue;
        if (dayOffset == 0 && doneTodayMap[habit.id] == true) continue;

        for (int idx = 0; idx < times.length; idx++) {
          final t = times[idx];
          final dt = DateTime(day.year, day.month, day.day, t.hour, t.minute);
          if (!dt.isAfter(currentTime)) continue;

          notices.add(
            ScheduledNotice(
              id: habitNotificationId(habit.id, dayOffset, idx),
              channelId: channelHabits,
              scheduledDate: dt,
              title: habit.title,
              body: 'Time to check in.',
              payload: 'anchor://habits',
              groupKey: habitsGroupKey,
              actionCategory: NoticeActionCategory.habit,
              itemId: habit.id,
            ),
          );
        }
      }
    }

    return notices;
  }

  /// Daily expense reminder and weekly spending summary over a 7-day rolling window.
  static List<ScheduledNotice> calculateExpenseReminders({
    required NotificationSettings settings,
    required bool hasLoggedToday,
    required List<ExpenseTransaction> transactions,
    required double monthlyAllowance,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    final today = AppDateUtils.dateOnly(currentTime);
    final notices = <ScheduledNotice>[];

    // 1. Daily expense reminder
    if (settings.expenseReminderEnabled) {
      final time = settings.expenseTimeOfDay;
      for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
        if (dayOffset == 0 && hasLoggedToday) continue;
        final day = today.add(Duration(days: dayOffset));
        final dt = DateTime(day.year, day.month, day.day, time.hour, time.minute);
        if (!dt.isAfter(currentTime)) continue;

        notices.add(
          ScheduledNotice(
            id: expenseDailyNotificationId(dayOffset),
            channelId: channelExpenses,
            scheduledDate: dt,
            title: "Log today's spending",
            body: 'Takes 10 seconds.',
            payload: 'anchor://quickadd?type=expense',
            actionCategory: NoticeActionCategory.expenseDaily,
          ),
        );
      }
    }

    // 2. Weekly spending summary
    if (settings.weeklySummaryEnabled) {
      final wTime = settings.weeklySummaryTimeOfDay;
      for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
        final day = today.add(Duration(days: dayOffset));
        if (day.weekday != settings.weeklySummaryWeekday) continue;
        final dt = DateTime(day.year, day.month, day.day, wTime.hour, wTime.minute);
        if (!dt.isAfter(currentTime)) continue;

        final summaryBody = computeWeeklySummaryBody(
          transactions: transactions,
          monthlyAllowance: monthlyAllowance,
          referenceDate: day,
        );

        notices.add(
          ScheduledNotice(
            id: weeklySummaryNotificationId(dayOffset),
            channelId: channelSummary,
            scheduledDate: dt,
            title: 'Your week in spending',
            body: summaryBody,
            payload: 'anchor://expenses',
          ),
        );
      }
    }

    return notices;
  }

  /// Computes weekly spending summary body from transactions and monthly allowance.
  static String computeWeeklySummaryBody({
    required List<ExpenseTransaction> transactions,
    required double monthlyAllowance,
    required DateTime referenceDate,
  }) {
    final refDay = AppDateUtils.dateOnly(referenceDate);
    final weekStart = refDay.subtract(Duration(days: refDay.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 6));

    double weekSpent = 0;
    final categoryTotals = <String, double>{};

    final monthStart = DateTime(refDay.year, refDay.month, 1);
    final nextMonthStart = DateTime(refDay.year, refDay.month + 1, 1);
    double monthOutflow = 0;

    for (final tx in transactions) {
      final localDate = AppDateUtils.dateOnly(tx.txDate.toLocal());
      if (tx.txType == 'spent') {
        if (!localDate.isBefore(weekStart) && !localDate.isAfter(weekEnd)) {
          weekSpent += tx.amount;
          categoryTotals[tx.category] =
              (categoryTotals[tx.category] ?? 0) + tx.amount;
        }
      }
      if (!localDate.isBefore(monthStart) && localDate.isBefore(nextMonthStart)) {
        if ((tx.txType == 'spent' && tx.account == 'debit') ||
            tx.txType == 'credit_payment') {
          monthOutflow += tx.amount;
        }
      }
    }

    final spentStr = AppDateUtils.formatCurrency(weekSpent);
    final left = (monthlyAllowance - monthOutflow).clamp(0.0, double.infinity);
    final leftStr = AppDateUtils.formatCurrency(left);

    if (weekSpent <= 0 || categoryTotals.isEmpty) {
      return '$spentStr spent this week · $leftStr left';
    }

    String topCategory = categoryTotals.keys.first;
    double topAmount = 0;
    categoryTotals.forEach((cat, amt) {
      if (amt > topAmount) {
        topAmount = amt;
        topCategory = cat;
      }
    });
    final pct = ((topAmount / weekSpent) * 100).round();
    return '$spentStr spent this week · Top: $topCategory $pct% · $leftStr left';
  }

  /// Calculates credit bill reminders (2 days before & on the due day at 8:00 PM).
  static List<ScheduledNotice> calculateCreditBillReminders({
    required NotificationSettings settings,
    required int? billDueDay,
    required double outstanding,
    DateTime? now,
  }) {
    if (!settings.creditBillReminderEnabled) return const [];
    if (billDueDay == null || billDueDay < 1 || billDueDay > 31) return const [];
    if (outstanding <= 0.005) return const [];

    final currentTime = now ?? DateTime.now();
    final dueDay = CreditMath.nextDueDate(billDueDay, currentTime);
    final twoDaysBefore = dueDay.subtract(const Duration(days: 2));
    final amountStr = AppDateUtils.formatCurrency(outstanding);

    final candidates = [
      (
        id: creditBillTwoDaysBeforeId(),
        date: twoDaysBefore,
        title: 'Credit bill due in 2 days',
        body: '$amountStr outstanding to repay.',
      ),
      (
        id: creditBillDueDayId(),
        date: dueDay,
        title: 'Credit bill due today',
        body: '$amountStr outstanding to repay.',
      ),
    ];

    final results = <ScheduledNotice>[];
    for (final c in candidates) {
      final candidateDt = DateTime(
        c.date.year,
        c.date.month,
        c.date.day,
        20,
        0,
      );
      if (candidateDt.isAfter(currentTime)) {
        results.add(
          ScheduledNotice(
            id: c.id,
            channelId: channelExpenses,
            scheduledDate: candidateDt,
            title: c.title,
            body: c.body,
            payload: 'anchor://expenses',
          ),
        );
      }
    }
    return results;
  }
}
