import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anchor/core/utils/expense_utils.dart';
import 'package:anchor/core/utils/streak_utils.dart';
import 'package:anchor/services/deep_link_service.dart';
import 'package:anchor/services/widget_snapshot.dart';
import 'package:anchor/services/widget_sync_service.dart';
import 'package:anchor/widgets/quick_add/quick_add_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('12 Single-Purpose Widget Provider and Snapshot Tests', () {
    test('WidgetSyncService defines all 12 single-purpose widget providers in order', () {
      expect(WidgetSyncService.widgetProviderNames, equals([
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
      ]));
      expect(WidgetSyncService.widgetProviderNames.length, equals(12));
    });

    test('WidgetHabitItem supports past7Days history serialization and deserialization', () {
      const item = WidgetHabitItem(
        id: 'h1',
        name: 'Gym',
        iconKey: 'fitness',
        doneToday: true,
        streak: 5,
        past7Days: [true, true, false, true, true, false, true],
      );

      final map = item.toJson();
      expect(map['past_7_days'], equals([true, true, false, true, true, false, true]));

      final restored = WidgetHabitItem.fromJson(map);
      expect(restored.past7Days, equals([true, true, false, true, true, false, true]));
    });
  });

  group('WidgetSnapshot Model & Schema Tests', () {
    test('Signed out snapshot has signedIn=false and empty lists', () {
      final snapshot = WidgetSnapshot.signedOut();
      expect(snapshot.schema, equals(1));
      expect(snapshot.signedIn, isFalse);
      expect(snapshot.tasksToday, isEmpty);
      expect(snapshot.tasksTotal, equals(0));
      expect(snapshot.tasksDone, equals(0));
      expect(snapshot.killIdleUnlocked, isFalse);
      expect(snapshot.exams, isEmpty);
      expect(snapshot.assignments, isEmpty);
      expect(snapshot.expense.hasAllowance, isFalse);
      expect(snapshot.habits, isEmpty);
    });

    test('WidgetSnapshot JSON roundtrip retains all values correctly', () {
      const snapshot = WidgetSnapshot(
        schema: 1,
        signedIn: true,
        updatedAt: '2026-11-24T12:00:00Z',
        tasksToday: [
          WidgetTaskItem(id: 't1', title: 'Calculus pset', done: true),
          WidgetTaskItem(id: 't2', title: 'Read history ch 4', done: false),
        ],
        tasksTotal: 2,
        tasksDone: 1,
        killIdleUnlocked: false,
        killIdleRemaining: 1,
        exams: [
          WidgetAcademicItem(
            id: 'e1',
            title: 'Midterm',
            subject: 'MATH101',
            date: '2026-11-28',
            itemType: 'exam',
            isCompleted: false,
          ),
        ],
        assignments: [
          WidgetAcademicItem(
            id: 'a1',
            title: 'Essay draft',
            subject: 'ENG201',
            date: '2026-11-26',
            itemType: 'assignment',
            isCompleted: false,
          ),
        ],
        expense: WidgetExpenseData(
          allowance: 10000.0,
          spent: 4500.0,
          remaining: 5500.0,
          currencySymbol: '₹',
          hasAllowance: true,
        ),
        habits: [
          WidgetHabitItem(
            id: 'h1',
            name: 'Gym',
            iconKey: 'fitness',
            doneToday: true,
            streak: 7,
          ),
        ],
        theme: WidgetThemeData(
          accentLight: '#7556E8',
          accentDark: '#A68BFF',
          onAccentLight: '#FFFFFF',
          onAccentDark: '#111111',
          accentSoftLight: '#ECE7FC',
          accentSoftDark: '#2B2245',
        ),
      );

      final jsonStr = snapshot.toJsonString();
      final restored = WidgetSnapshot.fromJsonString(jsonStr);

      expect(restored.schema, equals(1));
      expect(restored.signedIn, isTrue);
      expect(restored.tasksToday.length, equals(2));
      expect(restored.tasksToday[0].title, equals('Calculus pset'));
      expect(restored.tasksToday[0].done, isTrue);
      expect(restored.tasksDone, equals(1));
      expect(restored.tasksTotal, equals(2));
      expect(restored.killIdleUnlocked, isFalse);
      expect(restored.exams.length, equals(1));
      expect(restored.assignments.length, equals(1));
      expect(restored.expense.allowance, equals(10000.0));
      expect(restored.expense.remaining, equals(5500.0));
      expect(restored.habits.length, equals(1));
      expect(restored.habits[0].streak, equals(7));
      expect(restored.theme.accentLight, equals('#7556E8'));
    });

    test('WidgetSnapshot handles malformed or legacy JSON safely', () {
      final restored = WidgetSnapshot.fromJsonString('{"schema": 0}');
      expect(restored.schema, equals(0));
      expect(restored.signedIn, isFalse);
      expect(restored.tasksToday, isEmpty);

      final corrupt = WidgetSnapshot.fromJsonString('not valid json {]');
      expect(corrupt.signedIn, isFalse);
    });
  });

  group('Kill Idle Time Widget Rule Parity Tests', () {
    test('Empty task list keeps Kill Idle locked', () {
      final tasks = <WidgetTaskItem>[];
      final unlocked = tasks.isNotEmpty && tasks.every((t) => t.done);
      expect(unlocked, isFalse);
    });

    test('Partially completed tasks keep Kill Idle locked', () {
      const tasks = [
        WidgetTaskItem(id: '1', title: 'A', done: true),
        WidgetTaskItem(id: '2', title: 'B', done: false),
      ];
      final unlocked = tasks.isNotEmpty && tasks.every((t) => t.done);
      expect(unlocked, isFalse);
    });

    test('All completed tasks unlock Kill Idle', () {
      const tasks = [
        WidgetTaskItem(id: '1', title: 'A', done: true),
        WidgetTaskItem(id: '2', title: 'B', done: true),
      ];
      final unlocked = tasks.isNotEmpty && tasks.every((t) => t.done);
      expect(unlocked, isTrue);
    });
  });

  group('Expense Spending Tone Threshold Tests (74%, 75%, 100%, 101%)', () {
    const allowance = 1000.0;

    test('74% spent yields accent tone', () {
      final tone = getSpendingTone(740.0, allowance);
      expect(tone, equals(SpendingTone.accent));
    });

    test('75% spent yields warning tone', () {
      final tone = getSpendingTone(750.0, allowance);
      expect(tone, equals(SpendingTone.warning));
    });

    test('100% spent yields warning tone', () {
      final tone = getSpendingTone(1000.0, allowance);
      expect(tone, equals(SpendingTone.warning));
    });

    test('101% spent yields danger tone', () {
      final tone = getSpendingTone(1010.0, allowance);
      expect(tone, equals(SpendingTone.danger));
    });

    test('Zero allowance defaults to accent tone', () {
      final tone = getSpendingTone(100.0, 0.0);
      expect(tone, equals(SpendingTone.accent));
    });
  });

  group('Habit Streak Parity Tests', () {
    test('Calculates current streak correctly', () {
      final today = DateTime(2026, 11, 24);
      final logged = {
        DateTime(2026, 11, 24),
        DateTime(2026, 11, 23),
        DateTime(2026, 11, 22),
      };
      final streak = StreakUtils.currentStreak(logged, today);
      expect(streak, equals(3));
    });

    test('Returns 0 if no recent completions', () {
      final today = DateTime(2026, 11, 24);
      final logged = {
        DateTime(2026, 11, 20),
      };
      final streak = StreakUtils.currentStreak(logged, today);
      expect(streak, equals(0));
    });
  });

  group('Deep Link URL Parser Tests', () {
    test('parses anchor://home', () {
      final res = parseAnchorDeepLink(Uri.parse('anchor://home'));
      expect(res.action, equals(DeepLinkAction.home));
    });

    test('parses anchor://academics', () {
      final res = parseAnchorDeepLink(Uri.parse('anchor://academics'));
      expect(res.action, equals(DeepLinkAction.academics));
    });

    test('parses anchor://expenses', () {
      final res = parseAnchorDeepLink(Uri.parse('anchor://expenses'));
      expect(res.action, equals(DeepLinkAction.expenses));
    });

    test('parses anchor://habits', () {
      final res = parseAnchorDeepLink(Uri.parse('anchor://habits'));
      expect(res.action, equals(DeepLinkAction.habits));
    });

    test('parses anchor://quickadd with type variants', () {
      final task = parseAnchorDeepLink(Uri.parse('anchor://quickadd?type=task'));
      expect(task.action, equals(DeepLinkAction.quickAdd));
      expect(task.quickAddType, equals(QuickAddType.todo));

      final assign = parseAnchorDeepLink(Uri.parse('anchor://quickadd?type=assignment'));
      expect(assign.action, equals(DeepLinkAction.quickAdd));
      expect(assign.quickAddType, equals(QuickAddType.assignment));

      final exam = parseAnchorDeepLink(Uri.parse('anchor://quickadd?type=exam'));
      expect(exam.action, equals(DeepLinkAction.quickAdd));
      expect(exam.quickAddType, equals(QuickAddType.exam));

      final exp = parseAnchorDeepLink(Uri.parse('anchor://quickadd?type=expense'));
      expect(exp.action, equals(DeepLinkAction.quickAdd));
      expect(exp.quickAddType, equals(QuickAddType.expense));

      final habit = parseAnchorDeepLink(Uri.parse('anchor://quickadd?type=habit'));
      expect(habit.action, equals(DeepLinkAction.quickAdd));
      expect(habit.quickAddType, equals(QuickAddType.habit));

      final noType = parseAnchorDeepLink(Uri.parse('anchor://quickadd'));
      expect(noType.action, equals(DeepLinkAction.quickAdd));
      expect(noType.quickAddType, isNull);
    });

    test('parses anchor://killidle', () {
      final res = parseAnchorDeepLink(Uri.parse('anchor://killidle'));
      expect(res.action, equals(DeepLinkAction.killIdle));
    });

    test('ignores unknown anchor paths', () {
      final res = parseAnchorDeepLink(Uri.parse('anchor://unknown-route'));
      expect(res.action, equals(DeepLinkAction.unknown));
    });

    test('leaves OAuth redirect callback untouched', () {
      final res = parseAnchorDeepLink(Uri.parse('io.anchor.app://login-callback?code=123'));
      expect(res.action, equals(DeepLinkAction.unknown));
    });

    test('leaves external URLs untouched', () {
      final res = parseAnchorDeepLink(Uri.parse('https://anchor.app'));
      expect(res.action, equals(DeepLinkAction.unknown));
    });
  });

  group('Offline Pending Operations Queue Tests', () {
    test('Queues and decodes pending operations in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final ops = [
        {'type': 'task', 'id': 'task-123', 'timestamp': '2026-11-24T12:00:00Z'},
        {'type': 'habit', 'id': 'habit-456', 'timestamp': '2026-11-24T12:01:00Z'},
      ];

      await prefs.setString(WidgetSyncService.keyPendingOps, jsonEncode(ops));

      final raw = prefs.getString(WidgetSyncService.keyPendingOps);
      expect(raw, isNotNull);

      final decoded = jsonDecode(raw!) as List<dynamic>;
      expect(decoded.length, equals(2));
      expect(decoded[0]['type'], equals('task'));
      expect(decoded[0]['id'], equals('task-123'));
      expect(decoded[1]['type'], equals('habit'));
      expect(decoded[1]['id'], equals('habit-456'));
    });
  });
}
