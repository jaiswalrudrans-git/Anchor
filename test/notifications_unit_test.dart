import 'package:anchor/core/services/notification_scheduler.dart';
import 'package:anchor/models/academic_item.dart';
import 'package:anchor/models/expense_transaction.dart';
import 'package:anchor/models/habit.dart';
import 'package:anchor/models/notification_settings.dart';
import 'package:anchor/models/todo.dart';
import 'package:anchor/providers/notification_providers.dart';
import 'package:anchor/widgets/notifications/reminder_time_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('1. Notification ID Scheme & Collision Guarantee', () {
    test('Zero collisions across tasks, plan, academics, habits, expenses, summary, snoozes', () {
      final ids = <int>{};
      int total = 0;

      // 500 academic items x 5 slots
      for (int i = 0; i < 500; i++) {
        for (final slot in [0, 1, 4, 5]) {
          final nid = NotificationScheduler.academicNotificationId('acad-$i', slot);
          expect(nid, inInclusiveRange(100000000, 189999999));
          expect(ids.add(nid), isTrue);
          total++;
        }
      }

      // 200 habits x 7 days x 6 repeats
      for (int i = 0; i < 200; i++) {
        for (int d = 0; d < 7; d++) {
          for (int r = 0; r < 6; r++) {
            final nid = NotificationScheduler.habitNotificationId('habit-$i', d, r);
            expect(nid, inInclusiveRange(200000000, 289999999));
            expect(ids.add(nid), isTrue);
            total++;
          }
        }
      }

      // Expenses daily, credit bill, weekly summary
      for (int d = 0; d < 7; d++) {
        final eId = NotificationScheduler.expenseDailyNotificationId(d);
        final wId = NotificationScheduler.weeklySummaryNotificationId(d);
        expect(eId, inInclusiveRange(300000000, 300000009));
        expect(wId, inInclusiveRange(300000020, 300000029));
        expect(ids.add(eId), isTrue);
        expect(ids.add(wId), isTrue);
        total += 2;
      }
      expect(ids.add(NotificationScheduler.creditBillTwoDaysBeforeId()), isTrue);
      expect(ids.add(NotificationScheduler.creditBillDueDayId()), isTrue);
      total += 2;

      // 500 timed tasks
      for (int i = 0; i < 500; i++) {
        final nid = NotificationScheduler.taskNotificationId('todo-$i');
        expect(nid, inInclusiveRange(400000000, 489999999));
        expect(ids.add(nid), isTrue);
        total++;
      }

      // 30 days of morning + evening plan
      final base = DateTime(2026, 12, 1);
      for (int d = 0; d < 30; d++) {
        final day = base.add(Duration(days: d));
        final mId = NotificationScheduler.planNotificationId(day, isEvening: false);
        final eId = NotificationScheduler.planNotificationId(day, isEvening: true);
        expect(mId, inInclusiveRange(500000000, 500999999));
        expect(eId, inInclusiveRange(500000000, 500999999));
        expect(ids.add(mId), isTrue);
        expect(ids.add(eId), isTrue);
        total += 2;
      }

      // 500 snoozes
      for (int i = 0; i < 500; i++) {
        final nid = NotificationScheduler.snoozeNotificationId('task:todo-$i');
        expect(nid, inInclusiveRange(600000000, 689999999));
        expect(ids.add(nid), isTrue);
        total++;
      }

      expect(ids.add(NotificationScheduler.testNotificationId), isTrue);
      total++;
      expect(ids.length, total);
    });
  });

  group('2. Tasks & Daily Plan Schedule Computation', () {
    test('Past time guard for today vs future dates', () {
      final now = DateTime(2026, 12, 6, 14, 30);
      expect(
        ReminderTimeSheet.isPastForDate(
          DateTime(2026, 12, 6),
          const TimeOfDay(hour: 14, minute: 0),
          now,
        ),
        isTrue,
      );
      expect(
        ReminderTimeSheet.isPastForDate(
          DateTime(2026, 12, 6),
          const TimeOfDay(hour: 15, minute: 0),
          now,
        ),
        isFalse,
      );
      expect(
        ReminderTimeSheet.isPastForDate(
          DateTime(2026, 12, 7),
          const TimeOfDay(hour: 9, minute: 0),
          now,
        ),
        isFalse,
      );
    });

    test('Timed tasks schedule within 30 days and skip completed or past', () {
      final now = DateTime(2026, 12, 6, 10, 0);
      final todos = [
        Todo(
          id: 't1',
          userId: 'u1',
          title: 'Submit lab',
          scheduledDate: DateTime(2026, 12, 6),
          isCompleted: false,
          createdAt: now,
          remindTime: '18:00',
        ),
        Todo(
          id: 't2',
          userId: 'u1',
          title: 'Done task',
          scheduledDate: DateTime(2026, 12, 6),
          isCompleted: true,
          createdAt: now,
          remindTime: '18:00',
        ),
        Todo(
          id: 't3',
          userId: 'u1',
          title: 'Too far',
          scheduledDate: DateTime(2027, 2, 1),
          isCompleted: false,
          createdAt: now,
          remindTime: '18:00',
        ),
      ];

      final notices = NotificationScheduler.calculateTaskReminders(
        todos: todos,
        settings: const NotificationSettings(),
        now: now,
      );
      expect(notices.length, 1);
      expect(notices.first.title, 'Submit lab');
      expect(notices.first.body, 'Reminder');
      expect(notices.first.scheduledDate, DateTime(2026, 12, 6, 18, 0));
      expect(notices.first.actionCategory, NoticeActionCategory.task);
    });

    test('Morning rollover + plan merges and computes future days D+1, D+3, D+7', () {
      final now = DateTime(2026, 12, 6, 6, 0); // before 8:00 AM
      final todos = [
        for (int i = 1; i <= 7; i++)
          Todo(
            id: 'r$i',
            userId: 'u1',
            title: 'Roll $i',
            scheduledDate: DateTime(2026, 12, 6),
            isCompleted: false,
            rolloverCount: 1,
            createdAt: now,
          ),
        Todo(
          id: 'p1',
          userId: 'u1',
          title: 'New today',
          scheduledDate: DateTime(2026, 12, 6),
          isCompleted: false,
          createdAt: now,
        ),
      ];

      final notices = NotificationScheduler.calculateDailyPlanReminders(
        todos: todos,
        settings: const NotificationSettings(),
        now: now,
      );

      final mornings = notices.where((n) => n.scheduledDate.hour == 8).toList();
      final evenings = notices.where((n) => n.scheduledDate.hour == 20).toList();

      expect(mornings.length, 7);
      expect(evenings.length, 7);

      // Day 0 (today): 7 rolled over -> '+2 more' and 'Today: 8 tasks'
      expect(mornings[0].title, '7 tasks rolled over from yesterday');
      expect(mornings[0].lines, contains('+2 more'));
      expect(mornings[0].lines, contains('Today: 8 tasks'));

      // Day 3: all 8 tasks roll over into day 3 if nothing changes
      expect(mornings[3].title, '8 tasks rolled over from yesterday');
      expect(evenings[0].title, '8 tasks left today');
    });

    test('Empty day nudge & evening skip when nothing planned', () {
      final now = DateTime(2026, 12, 6, 6, 0);
      final notices = NotificationScheduler.calculateDailyPlanReminders(
        todos: const [],
        settings: const NotificationSettings(),
        now: now,
      );

      final mornings = notices.where((n) => n.scheduledDate.hour == 8).toList();
      final evenings = notices.where((n) => n.scheduledDate.hour == 20).toList();

      expect(mornings.length, 7);
      expect(mornings.first.title, 'Plan your day');
      expect(mornings.first.body, 'Add your first task for today.');
      expect(mornings.first.actionCategory, NoticeActionCategory.emptyPlan);
      expect(evenings, isEmpty);
    });
  });

  group('3. Habit Evenly Spaced Times & Scheduling', () {
    test('Start 10:00 AM, 5 reminders, until 6:00 PM -> 10:00, 12:00, 2:00, 4:00, 6:00', () {
      final times = NotificationScheduler.computeHabitReminderTimes(
        start: const TimeOfDay(hour: 10, minute: 0),
        repeatCount: 5,
        until: const TimeOfDay(hour: 18, minute: 0),
      );
      expect(times, isNotNull);
      expect(times!.length, 5);
      expect(times[0], const TimeOfDay(hour: 10, minute: 0));
      expect(times[1], const TimeOfDay(hour: 12, minute: 0));
      expect(times[2], const TimeOfDay(hour: 14, minute: 0));
      expect(times[3], const TimeOfDay(hour: 16, minute: 0));
      expect(times[4], const TimeOfDay(hour: 18, minute: 0));
    });

    test('Rejects until <= start and spacing < 30 min', () {
      expect(
        NotificationScheduler.computeHabitReminderTimes(
          start: const TimeOfDay(hour: 18, minute: 0),
          repeatCount: 2,
          until: const TimeOfDay(hour: 18, minute: 0),
        ),
        isNull,
      );
      expect(
        NotificationScheduler.computeHabitReminderTimes(
          start: const TimeOfDay(hour: 10, minute: 0),
          repeatCount: 4,
          until: const TimeOfDay(hour: 11, minute: 0), // 60 min / 3 = 20 min < 30
        ),
        isNull,
      );
    });

    test('Check-off cancels today only, keeps future scheduled weekdays, sets groupKey', () {
      final now = DateTime(2026, 12, 6, 8, 0); // Sunday
      final habit = Habit(
        id: 'h1',
        userId: 'u1',
        title: 'Hydrate',
        createdAt: now,
        scheduledDays: const [1, 7], // Mon & Sun
        reminderEnabled: true,
        reminderTime: '10:00',
        reminderRepeatCount: 2,
        reminderUntil: '12:00',
      );

      final notDone = NotificationScheduler.calculateHabitReminders(
        habits: [habit],
        doneTodayMap: const {},
        settings: const NotificationSettings(),
        now: now,
      );
      // Today (Sun) x2 + Mon x2 = 4 notices
      expect(notDone.length, 4);
      expect(notDone.every((n) => n.groupKey == NotificationScheduler.habitsGroupKey), isTrue);

      final doneToday = NotificationScheduler.calculateHabitReminders(
        habits: [habit],
        doneTodayMap: const {'h1': true},
        settings: const NotificationSettings(),
        now: now,
      );
      // Today skipped -> only Mon x2 = 2 notices
      expect(doneToday.length, 2);
      expect(doneToday.every((n) => n.scheduledDate.day == 7), isTrue);
    });
  });

  group('4. Academics Fixed Times & Extra Assignment Reminder', () {
    test('Exam has fixed day-before 8 PM and morning-of 8 AM', () {
      final now = DateTime(2026, 12, 1, 10, 0);
      final exam = AcademicItem(
        id: 'e1',
        userId: 'u1',
        title: 'DBMS Final',
        itemType: 'exam',
        dueDate: DateTime(2026, 12, 5),
        isCompleted: false,
        createdAt: now,
      );

      final notices = NotificationScheduler.calculateAcademicReminders(
        item: exam,
        settings: const NotificationSettings(),
        now: now,
      );
      expect(notices.length, 2);
      expect(notices[0].scheduledDate, DateTime(2026, 12, 4, 20, 0));
      expect(notices[1].scheduledDate, DateTime(2026, 12, 5, 8, 0));
    });

    test('Assignment has fixed day-before 8 PM plus optional extra remindAt', () {
      final now = DateTime(2026, 12, 1, 10, 0);
      final assignment = AcademicItem(
        id: 'a1',
        userId: 'u1',
        title: 'OS Lab 3',
        itemType: 'assignment',
        dueDate: DateTime(2026, 12, 5),
        isCompleted: false,
        createdAt: now,
        remindAt: DateTime(2026, 12, 3, 16, 30),
      );

      final notices = NotificationScheduler.calculateAcademicReminders(
        item: assignment,
        settings: const NotificationSettings(),
        now: now,
      );
      expect(notices.length, 2);
      expect(notices[0].scheduledDate, DateTime(2026, 12, 4, 20, 0));
      expect(notices[1].scheduledDate, DateTime(2026, 12, 3, 16, 30));
      expect(notices[1].title, contains('Reminder: OS Lab 3'));
    });
  });

  group('5. Expenses Daily Skip & Weekly Summary', () {
    test('Daily expense reminder skips today when logged today', () {
      final now = DateTime(2026, 12, 6, 14, 0); // Sunday
      final notices = NotificationScheduler.calculateExpenseReminders(
        settings: const NotificationSettings(weeklySummaryEnabled: false),
        hasLoggedToday: true,
        transactions: const [],
        monthlyAllowance: 5000,
        now: now,
      );
      expect(notices.length, 6);
      expect(notices.first.scheduledDate.day, 7);
    });

    test('Weekly summary computes spent, top category %, and left', () {
      final refDate = DateTime(2026, 12, 6); // Sunday
      final txs = [
        ExpenseTransaction(
          id: '1',
          userId: 'u1',
          title: 'Lunch',
          category: 'Food',
          amount: 420,
          txType: 'spent',
          txDate: DateTime(2026, 12, 4, 13, 0),
        ),
        ExpenseTransaction(
          id: '2',
          userId: 'u1',
          title: 'Metro',
          category: 'Travel',
          amount: 580,
          txType: 'spent',
          txDate: DateTime(2026, 12, 5, 9, 0),
        ),
      ];
      final body = NotificationScheduler.computeWeeklySummaryBody(
        transactions: txs,
        monthlyAllowance: 3000,
        referenceDate: refDate,
      );
      expect(body, contains('spent this week'));
      expect(body, contains('Top: Travel 58%'));
      expect(body, contains('left'));
    });
  });

  group('6. Snooze Parser Table', () {
    final validCases = <String, int>{
      '45': 45,
      '45m': 45,
      '45 min': 45,
      '90 minutes': 90,
      '10 min': 10,
      '1 hour': 60,
      '2h': 120,
      '1.5h': 90,
      '1h30': 90,
      '1h 30m': 90,
      '1': 1,
      '12h': 720,
    };

    for (final entry in validCases.entries) {
      test('Parses "${entry.key}" -> ${entry.value} min', () {
        expect(
          NotificationScheduler.parseSnoozeDuration(entry.key),
          Duration(minutes: entry.value),
        );
      });
    }

    final invalidCases = [null, '', 'abc', '0', '0m', '-5', '13h', '721', '1h65'];
    for (final input in invalidCases) {
      test('Rejects invalid "$input"', () {
        expect(NotificationScheduler.parseSnoozeDuration(input), isNull);
      });
    }
  });

  group('7. NotificationBudget & Settings Migration', () {
    test('Budget caps at 400 and keeps today/tomorrow completely', () {
      final now = DateTime(2026, 12, 6, 8, 0);
      final candidates = <ScheduledNotice>[
        for (int i = 0; i < 50; i++)
          ScheduledNotice(
            id: i,
            channelId: NotificationScheduler.channelTasks,
            scheduledDate: DateTime(2026, 12, 6, 10, 0).add(Duration(minutes: i)),
            title: 'Today $i',
            body: 'Reminder',
            payload: 'anchor://home',
          ),
        for (int i = 50; i < 450; i++)
          ScheduledNotice(
            id: i,
            channelId: NotificationScheduler.channelTasks,
            scheduledDate: DateTime(2026, 12, 10, 10, 0).add(Duration(minutes: i)),
            title: 'Later $i',
            body: 'Reminder',
            payload: 'anchor://home',
          ),
      ];

      final res = NotificationBudget.apply(candidates, now: now);
      expect(res.scheduled.length, 400);
      expect(res.dropped.length, 50);
      expect(
        res.scheduled.where((n) => n.scheduledDate.day == 6).length,
        50,
      );
    });

    test('Settings defaults & v1->v2 migration', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      const defaults = NotificationSettings();
      expect(defaults.morningTime, '08:00');
      expect(defaults.eveningTime, '20:00');
      expect(defaults.expenseReminderTime, '21:00');
      expect(defaults.weeklySummaryWeekday, DateTime.sunday);
      expect(defaults.weeklySummaryTime, '20:00');

      const v1Json = '{"expense_reminder_time":"22:30","expense_reminder_enabled":false,"quiet_hours_enabled":true,"habit_configs":{"h1":{"enabled":true,"time":"09:15"}}}';
      final migrated = NotificationSettingsNotifier.migrateV1Settings(v1Json, prefs);
      expect(migrated.expenseReminderTime, '22:30');
      expect(migrated.expenseReminderEnabled, isFalse);
      expect(
        prefs.getString('notif_v2_pending_habit_migration'),
        contains('09:15'),
      );
    });
  });
}
