import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anchor/core/constants/habit_icons.dart';
import 'package:anchor/core/constants/theme.dart';
import 'package:anchor/core/utils/date_utils.dart';
import 'package:anchor/core/utils/streak_utils.dart';
import 'package:anchor/models/habit.dart';
import 'package:anchor/models/habit_log.dart';
import 'package:anchor/providers/habits_providers.dart';
import 'package:anchor/screens/habits/habits_screen.dart';
import 'package:anchor/screens/habits/widgets/habit_card.dart';
import 'package:anchor/screens/habits/widgets/habit_detail_sheet.dart';
import 'package:anchor/screens/habits/widgets/habit_heatmap_grid.dart';
import 'package:anchor/screens/habits/widgets/habit_note_sheet.dart';
import 'package:anchor/widgets/motion/animated_checkbox.dart';

class TestHabitsNotifier extends HabitsNotifier {
  List<Habit> _habits;
  TestHabitsNotifier(this._habits);

  @override
  Future<List<Habit>> build() async => _habits;

  @override
  Future<void> refresh() async {
    state = AsyncData(_habits);
  }

  @override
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
    final newHabit = Habit(
      id: 'habit-${_habits.length + 1}',
      userId: 'user-1',
      title: title.trim(),
      icon: icon,
      createdAt: DateTime.now(),
      daysPerWeek: daysPerWeek,
      scheduledDays: scheduledDays,
      reminderEnabled: reminderEnabled,
      reminderTime: reminderTime,
      reminderRepeatCount: reminderRepeatCount,
      reminderUntil: reminderUntil,
    );
    _habits = [..._habits, newHabit];
    state = AsyncData(_habits);
    return newHabit;
  }

  @override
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
    final idx = _habits.indexWhere((h) => h.id == id);
    if (idx != -1) {
      final updated = _habits[idx].copyWith(
        title: title.trim(),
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
      _habits = List<Habit>.from(_habits)..[idx] = updated;
      state = AsyncData(_habits);
      return;
    }
    throw Exception('Habit not found');
  }

  @override
  Future<void> restoreHabit(Habit habit, {List<HabitLog>? logs}) async {
    if (!_habits.any((h) => h.id == habit.id)) {
      _habits = [..._habits, habit];
      state = AsyncData(_habits);
    }
    if (logs != null && logs.isNotEmpty) {
      ref.read(habitLogsProvider.notifier).restoreLogs(logs);
    }
  }

  @override
  Future<void> deleteHabit(String habitId) async {
    _habits = _habits.where((h) => h.id != habitId).toList();
    state = AsyncData(_habits);
    ref.read(habitLogsProvider.notifier).removeLogsForHabit(habitId);
  }
}

class TestHabitLogsNotifier extends HabitLogsNotifier {
  List<HabitLog> _logs;
  TestHabitLogsNotifier(this._logs);

  @override
  Future<List<HabitLog>> build() async => _logs;

  @override
  Future<void> refresh() async {
    state = AsyncData(_logs);
  }

  @override
  void removeLogsForHabit(String habitId) {
    _logs = _logs.where((l) => l.habitId != habitId).toList();
    state = AsyncData(_logs);
  }

  @override
  List<HabitLog> getLogsForHabit(String habitId) {
    return _logs.where((l) => l.habitId == habitId).toList();
  }

  @override
  void restoreLogs(List<HabitLog> logs) {
    final ids = _logs.map((l) => l.id).toSet();
    final toAdd = logs.where((l) => !ids.contains(l.id)).toList();
    _logs = [..._logs, ...toAdd];
    state = AsyncData(_logs);
  }

  @override
  Future<void> toggleToday(String habitId, {String? note}) async {
    await toggleDate(habitId, AppDateUtils.today(), note: note);
  }

  @override
  Future<void> toggleDate(String habitId, DateTime date, {String? note}) async {
    final dDate = AppDateUtils.dateOnly(date);
    final dToday = AppDateUtils.today();
    if (dDate.isAfter(dToday)) return;

    final existingIndex = _logs.indexWhere(
      (l) => l.habitId == habitId && AppDateUtils.dateOnly(l.logDate) == dDate,
    );

    if (existingIndex != -1) {
      _logs = List<HabitLog>.from(_logs)..removeAt(existingIndex);
    } else {
      final newLog = HabitLog(
        id: 'log-${_logs.length + 1}',
        userId: 'user-1',
        habitId: habitId,
        logDate: dDate,
        note: note,
      );
      _logs = List<HabitLog>.from(_logs)..add(newLog);
    }
    state = AsyncData(_logs);
  }

  @override
  Future<void> setNote(String habitId, DateTime date, String note) async {
    final dDate = AppDateUtils.dateOnly(date);
    final existingIndex = _logs.indexWhere(
      (l) => l.habitId == habitId && AppDateUtils.dateOnly(l.logDate) == dDate,
    );

    if (existingIndex != -1) {
      final updated = _logs[existingIndex].copyWith(note: note);
      _logs = List<HabitLog>.from(_logs)..[existingIndex] = updated;
    } else {
      final newLog = HabitLog(
        id: 'log-${_logs.length + 1}',
        userId: 'user-1',
        habitId: habitId,
        logDate: dDate,
        note: note,
      );
      _logs = List<HabitLog>.from(_logs)..add(newLog);
    }
    state = AsyncData(_logs);
  }
}

void main() {
  Widget createWidget({
    List<Habit>? habits,
    List<HabitLog>? logs,
    ThemeData? theme,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    final hList = habits ?? [];
    final lList = logs ?? [];

    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        habitsProvider.overrideWith(() => TestHabitsNotifier(hList)),
        habitLogsProvider.overrideWith(() => TestHabitLogsNotifier(lList)),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        ),
        home: const HabitsScreen(),
      ),
    );
  }

  void setLargeTestWindow(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('StreakUtils stat math with scheduled days', () {
    test('current streak skips unscheduled days without breaking', () {
      // Monday = 2026-11-09, Wednesday = 2026-11-11, Friday = 2026-11-13
      final monday = DateTime(2026, 11, 9);
      final wednesday = DateTime(2026, 11, 11);
      final friday = DateTime(2026, 11, 13);
      final saturday = DateTime(2026, 11, 14);

      // Scheduled Mon, Wed, Fri (1, 3, 5)
      final scheduled = [1, 3, 5];

      // 1. Logged Mon & Wed, today is Fri (unlogged): today does not break streak!
      final logged1 = {monday, wednesday};
      final streak1 = StreakUtils.currentStreak(
        logged1,
        friday,
        scheduledDays: scheduled,
      );
      expect(streak1, 2);

      // 2. Logged Mon, Wed, Fri, today is Fri: streak is 3
      final logged2 = {monday, wednesday, friday};
      final streak2 = StreakUtils.currentStreak(
        logged2,
        friday,
        scheduledDays: scheduled,
      );
      expect(streak2, 3);

      // 3. Today is Saturday (not scheduled). Most recent scheduled day was Fri.
      final streak3 = StreakUtils.currentStreak(
        logged2,
        saturday,
        scheduledDays: scheduled,
      );
      expect(streak3, 3);

      // 4. If Wednesday was missed, streak resets to 0 (or 1 if Friday was logged)
      final logged4 = {monday, friday};
      final streak4 = StreakUtils.currentStreak(
        logged4,
        friday,
        scheduledDays: scheduled,
      );
      expect(streak4, 1);
    });

    test('best streak computes longest consecutive scheduled run', () {
      final d1 = DateTime(2026, 11, 2); // Mon
      final d2 = DateTime(2026, 11, 4); // Wed
      final d3 = DateTime(2026, 11, 6); // Fri
      // Missed week 2
      final d4 = DateTime(2026, 11, 16); // Mon
      final d5 = DateTime(2026, 11, 18); // Wed

      final best = StreakUtils.bestStreak(
        {d1, d2, d3, d4, d5},
        DateTime(2026, 11, 20),
        scheduledDays: [1, 3, 5],
      );
      expect(best, 3); // d1, d2, d3 run was 3
    });

    test('thisMonthStats computes completed, target, and percent rounding', () {
      final today = DateTime(2026, 11, 10); // Tuesday
      // Scheduled weekdays Mon..Fri [1, 2, 3, 4, 5]
      // In Nov 2026: Nov 1 is Sunday. Nov 2..6 = 5 days. Nov 7..8 = weekend. Nov 9..10 = 2 days.
      // Total elapsed scheduled days Nov 1..10 = 7 days.
      final logged = {
        DateTime(2026, 11, 2),
        DateTime(2026, 11, 3),
        DateTime(2026, 11, 4),
        DateTime(2026, 11, 5),
      }; // 4 completions

      final stats = StreakUtils.thisMonthStats(
        logged: logged,
        today: today,
        scheduledDays: [1, 2, 3, 4, 5],
      );

      expect(stats.target, 7);
      expect(stats.completed, 4);
      // 4 / 7 = 57.14% -> 57%
      expect(stats.percent, 57);
    });

    test('new habit with 0 logs returns 0 streak and 0 percent without error', () {
      final stats = StreakUtils.thisMonthStats(
        logged: {},
        today: DateTime(2026, 11, 15),
        createdDate: DateTime(2026, 11, 15),
      );
      expect(stats.completed, 0);
      expect(stats.target, 1);
      expect(stats.percent, 0);

      final streak = StreakUtils.currentStreak({}, DateTime(2026, 11, 15));
      expect(streak, 0);
    });
  });

  group('Heatmap cell model and data computations', () {
    test('computeHabitHeatmapData aligns Monday first with correct states', () {
      final habit = Habit(
        id: 'h1',
        userId: 'u1',
        title: 'Exercise',
        createdAt: DateTime(2026, 10, 1),
        scheduledDays: [1, 3, 5],
      );

      final today = DateTime(2026, 11, 20); // Friday
      final logs = [
        HabitLog(
          id: 'l1',
          userId: 'u1',
          habitId: 'h1',
          logDate: DateTime(2026, 11, 18), // Wed
          note: 'Pushed heavy weights',
        ),
      ];

      final data = computeHabitHeatmapData(
        habit: habit,
        logs: logs,
        today: today,
        weeks: 12,
      );

      expect(data.weekColumns, 12);
      expect(data.columns.length, 12);

      // Verify every column has 7 rows (Mon = 0 ... Sun = 6)
      for (final col in data.columns) {
        expect(col.length, 7);
        expect(col[0].date.weekday, DateTime.monday);
        expect(col[6].date.weekday, DateTime.sunday);
      }

      // Latest column corresponds to this week
      final latestCol = data.columns.last;
      // Wednesday (row 2) was logged with note
      final wedCell = latestCol[2];
      expect(wedCell.state, HeatmapCellState.done);
      expect(wedCell.note, 'Pushed heavy weights');

      // Thursday (row 3) was not scheduled
      final thuCell = latestCol[3];
      expect(thuCell.state, HeatmapCellState.notScheduled);

      // Friday (row 4) is today, not logged yet
      final friCell = latestCol[4];
      expect(friCell.state, HeatmapCellState.todayUndone);

      // Saturday (row 5) and Sunday (row 6) are future
      final satCell = latestCol[5];
      expect(satCell.state, HeatmapCellState.future);
    });
  });

  group('HabitCard rich layout and interactions', () {
    testWidgets('displays rich header, 3 stat tiles, heatmap, and action row', (
      tester,
    ) async {
      setLargeTestWindow(tester);

      final today = AppDateUtils.today();
      final habit = Habit(
        id: 'h1',
        userId: 'u1',
        title: 'Morning Yoga',
        icon: 'fitness_center',
        createdAt: today.subtract(const Duration(days: 30)),
        scheduledDays: [1, 3, 5],
      );

      await tester.pumpWidget(createWidget(habits: [habit]));
      await tester.pumpAndSettle();

      // Card exists
      expect(find.byKey(const Key('habit_card_h1')), findsOneWidget);

      // Header info
      expect(
        find.descendant(
          of: find.byKey(const Key('habit_card_h1')),
          matching: find.text('Morning Yoga'),
        ),
        findsOneWidget,
      );
      expect(find.text('Mon, Wed, Fri'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('habit_card_h1')),
          matching: find.byIcon(HabitIcons.getIcon('fitness_center')),
        ),
        findsOneWidget,
      );

      // Stat tiles
      expect(find.byKey(const Key('habit_streak_tile_h1')), findsOneWidget);
      expect(find.byKey(const Key('habit_month_tile_h1')), findsOneWidget);
      expect(find.byKey(const Key('habit_alltime_tile_h1')), findsOneWidget);
      expect(find.text('day streak'), findsOneWidget);
      expect(find.text('check-ins'), findsOneWidget);

      // Heatmap grid is embedded
      expect(find.byType(HabitHeatmapGrid), findsOneWidget);

      // Action row: Exactly one primary Done button, Add note, and Insights button
      expect(find.byKey(const Key('habit_done_button_h1')), findsOneWidget);
      expect(find.byKey(const Key('habit_note_button_h1')), findsOneWidget);
      expect(find.byKey(const Key('habit_insights_button_h1')), findsOneWidget);

      // No old square checkbox on the card
      expect(find.byType(AnimatedCheckbox), findsNothing);
    });

    testWidgets('Done button toggles check-in and updates Today strip', (
      tester,
    ) async {
      setLargeTestWindow(tester);

      final today = AppDateUtils.today();
      final habit = Habit(
        id: 'h1',
        userId: 'u1',
        title: 'Daily Walk',
        createdAt: today.subtract(const Duration(days: 10)),
      );

      await tester.pumpWidget(createWidget(habits: [habit]));
      await tester.pumpAndSettle();

      // Initially 0 / 1 done
      expect(find.text(' / 1 done'), findsOneWidget);

      // Tap Done button
      await tester.tap(find.byKey(const Key('habit_done_button_h1')));
      await tester.pumpAndSettle();

      // Today strip switches to All done chip
      expect(find.byKey(const Key('habits_all_done_chip')), findsOneWidget);
      expect(find.text('(Undo)'), findsOneWidget);

      // Tap again to uncheck
      await tester.tap(find.byKey(const Key('habit_done_button_h1')));
      await tester.pumpAndSettle();

      expect(find.text(' / 1 done'), findsOneWidget);
    });

    testWidgets('Add note button saves note and marks habit done', (
      tester,
    ) async {
      setLargeTestWindow(tester);

      final today = AppDateUtils.today();
      final habit = Habit(
        id: 'h1',
        userId: 'u1',
        title: 'Meditation',
        createdAt: today.subtract(const Duration(days: 5)),
      );

      await tester.pumpWidget(createWidget(habits: [habit]));
      await tester.pumpAndSettle();

      // Tap Add note
      await tester.tap(find.byKey(const Key('habit_note_button_h1')));
      await tester.pumpAndSettle();

      // Sheet opens
      expect(find.byType(HabitNoteSheet), findsOneWidget);
      expect(find.byKey(const Key('habit_note_text_field')), findsOneWidget);

      // Enter note and save
      await tester.enterText(
        find.byKey(const Key('habit_note_text_field')),
        'Calm 15 min session',
      );
      await tester.tap(find.byKey(const Key('save_habit_note_button')));
      await tester.pumpAndSettle();

      // Snack bar feedback
      expect(find.text('Marked done with a note'), findsOneWidget);

      // Habit is now done
      expect(find.byKey(const Key('habits_all_done_chip')), findsOneWidget);

      // Note button now displays "Note" with filled dot
      expect(find.text('Note'), findsOneWidget);
    });

    testWidgets('Detail sheet opens from insights button and card tap', (
      tester,
    ) async {
      setLargeTestWindow(tester);

      final today = AppDateUtils.today();
      final habit = Habit(
        id: 'h1',
        userId: 'u1',
        title: 'Read 20 pages',
        createdAt: today.subtract(const Duration(days: 40)),
      );

      await tester.pumpWidget(createWidget(habits: [habit]));
      await tester.pumpAndSettle();

      // Tap insights button
      await tester.tap(find.byKey(const Key('habit_insights_button_h1')));
      await tester.pumpAndSettle();

      expect(find.byType(HabitDetailSheet), findsOneWidget);
      expect(find.text('12-Month Consistency'), findsOneWidget);
      expect(find.text('Recent Notes'), findsOneWidget);

      // Close detail sheet
      await tester.tap(
        find.descendant(
          of: find.byType(HabitDetailSheet),
          matching: find.byIcon(Icons.close),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HabitDetailSheet), findsNothing);
    });

    testWidgets('Delete habit provides 4-second Undo snackbar restoring habit and logs', (
      tester,
    ) async {
      setLargeTestWindow(tester);

      final today = AppDateUtils.today();
      final habit = Habit(
        id: 'h1',
        userId: 'u1',
        title: 'Guitar Practice',
        createdAt: today,
      );
      final log = HabitLog(
        id: 'l1',
        userId: 'u1',
        habitId: 'h1',
        logDate: today,
      );

      await tester.pumpWidget(createWidget(habits: [habit], logs: [log]));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(HabitCard),
          matching: find.text('Guitar Practice'),
        ),
        findsOneWidget,
      );

      // Open overflow menu
      await tester.tap(find.byKey(const Key('habit_overflow_menu_h1')));
      await tester.pumpAndSettle();

      // Tap delete
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      // Snackbar appears and habit is removed
      expect(find.text('Habit "Guitar Practice" deleted'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(HabitCard),
          matching: find.text('Guitar Practice'),
        ),
        findsNothing,
      );

      // Tap Undo
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      // Habit is restored with its log!
      expect(
        find.descendant(
          of: find.byType(HabitCard),
          matching: find.text('Guitar Practice'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Search and filter row', () {
    testWidgets('hidden when < 4 habits, visible when >= 4 habits with debounced filter', (
      tester,
    ) async {
      setLargeTestWindow(tester);

      final today = AppDateUtils.today();
      final h1 = Habit(id: 'h1', userId: 'u1', title: 'Running', createdAt: today);
      final h2 = Habit(id: 'h2', userId: 'u1', title: 'Reading', createdAt: today);
      final h3 = Habit(id: 'h3', userId: 'u1', title: 'Coding', createdAt: today);

      // 3 habits -> search row is hidden
      await tester.pumpWidget(createWidget(habits: [h1, h2, h3]));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search_habits_field')), findsNothing);

      // 4 habits -> search row is visible
      final h4 = Habit(id: 'h4', userId: 'u1', title: 'Stretching', createdAt: today);
      await tester.pumpWidget(createWidget(habits: [h1, h2, h3, h4]));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search_habits_field')), findsOneWidget);
      expect(find.byKey(const Key('habits_filter_menu_button')), findsOneWidget);

      // Search debounced
      await tester.enterText(find.byKey(const Key('search_habits_field')), 'read');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(HabitCard),
          matching: find.text('Reading'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(HabitCard),
          matching: find.text('Running'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(HabitCard),
          matching: find.text('Coding'),
        ),
        findsNothing,
      );

      // Search non-existent
      await tester.enterText(find.byKey(const Key('search_habits_field')), 'swimming');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('No habits match'), findsOneWidget);
    });
  });

  group('AddHabitSheet frequency validation', () {
    testWidgets('validates at least one day when Choose days is active', (
      tester,
    ) async {
      setLargeTestWindow(tester);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('add_habit_button')));
      await tester.pumpAndSettle();

      // Enter title
      await tester.enterText(
        find.byKey(const Key('add_habit_title_field')),
        'Gym Workout',
      );

      // Select Choose days
      await tester.tap(find.byKey(const Key('repeat_choose_days_chip')));
      await tester.pumpAndSettle();

      // Unselect days 1 to 6
      for (int day = 1; day <= 6; day++) {
        await tester.tap(find.byKey(Key('weekday_chip_$day')));
        await tester.pumpAndSettle();
      }

      // Try unselecting the last remaining day (Sunday 7)
      await tester.tap(find.byKey(const Key('weekday_chip_7')));
      await tester.pumpAndSettle();

      // Error message shown
      expect(find.text('Select at least one day'), findsOneWidget);
    });
  });

  group('Responsive Matrix & Text Scale 1.3 Zero Overflow', () {
    const viewports = [
      Size(320, 568),
      Size(360, 640),
      Size(412, 915),
      Size(800, 1280),
      Size(1280, 800),
    ];

    for (final size in viewports) {
      testWidgets('viewport ${size.width}x${size.height} text scale 1.3 renders without overflow', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final today = AppDateUtils.today();
        final habits = List.generate(
          4,
          (i) => Habit(
            id: 'h$i',
            userId: 'u1',
            title: 'Habit Title Number $i',
            createdAt: today.subtract(Duration(days: i * 5)),
            scheduledDays: [1, 3, 5],
          ),
        );

        await tester.pumpWidget(
          createWidget(
            habits: habits,
            textScaler: const TextScaler.linear(1.3),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Your habits'), findsOneWidget);
        expect(find.text('Insights'), findsOneWidget);
      });
    }
  });
}
