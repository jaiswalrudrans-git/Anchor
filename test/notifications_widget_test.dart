import 'package:anchor/core/constants/theme.dart';
import 'package:anchor/core/services/notification_service.dart';
import 'package:anchor/models/academic_item.dart';
import 'package:anchor/models/expense_transaction.dart';
import 'package:anchor/models/habit.dart';
import 'package:anchor/models/notification_settings.dart';
import 'package:anchor/models/todo.dart';
import 'package:anchor/providers/habits_providers.dart';
import 'package:anchor/screens/home/widgets/todo_item_row.dart';
import 'package:anchor/screens/notifications/notifications_screen.dart';
import 'package:anchor/widgets/notifications/habit_reminder_section.dart';
import 'package:anchor/widgets/notifications/notification_permission_sheet.dart';
import 'package:anchor/widgets/notifications/reminder_time_sheet.dart';
import 'package:anchor/widgets/quick_add/forms/assignment_form_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class FakeNotificationService extends NotificationService {
  bool testNotificationCalled = false;
  bool areNotificationsEnabledResult = true;
  bool requestPermissionResult = true;
  bool openSettingsCalled = false;

  @override
  bool get isSupportedPlatform => true;

  @override
  Future<void> initialize({
    void Function(NotificationResponse)? onResponse,
  }) async {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('UTC'));
  }

  @override
  Future<bool> areNotificationsEnabled() async => areNotificationsEnabledResult;

  @override
  Future<bool> requestNotificationsPermission() async =>
      requestPermissionResult;

  @override
  Future<bool> canScheduleExactNotifications() async => true;

  @override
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
  }) async {}

  @override
  Future<void> openNotificationSettings() async {
    openSettingsCalled = true;
  }

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> showTestNotification({
    String channelId = NotificationService.tasksChannelId,
    String? title,
    String? body,
    String payload = 'anchor://home',
    int id = 999999999,
  }) async {
    testNotificationCalled = true;
  }
}

class FakeHabitsNotifier extends HabitsNotifier {
  final List<Habit> initialHabits;
  FakeHabitsNotifier(this.initialHabits);

  @override
  Future<List<Habit>> build() async => initialHabits;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNotificationService fakeService;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    fakeService = FakeNotificationService();
  });

  Widget buildTestWidget({
    required Widget child,
    List<dynamic> overrides = const [],
    double textScale = 1.0,
    Size surfaceSize = const Size(360, 640),
  }) {
    return ProviderScope(
      overrides: [
        notificationServiceProvider.overrideWithValue(fakeService),
        ...overrides.cast(),
      ],
      child: MaterialApp(
        theme: buildTheme(Brightness.light, AppAccent.iris),
        home: MediaQuery(
          data: MediaQueryData(
            size: surfaceSize,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child,
        ),
      ),
    );
  }

  group('Notifications Pre-Permission Sheet Tests', () {
    testWidgets('Pre-permission sheet renders title, body, and action buttons',
        (tester) async {
      await tester.pumpWidget(
        buildTestWidget(
          child: const Scaffold(body: NotificationPermissionSheet()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stay on track with reminders'), findsOneWidget);
      expect(find.byKey(const Key('turn_on_reminders_button')), findsOneWidget);
      expect(find.byKey(const Key('not_now_reminders_button')), findsOneWidget);
    });
  });

  group('ReminderTimeSheet & Task Bell Tests', () {
    testWidgets('ReminderTimeSheet disables past hours for today', (tester) async {
      final now = DateTime(2026, 12, 6, 15, 0); // 3:00 PM
      await tester.pumpWidget(
        buildTestWidget(
          child: Scaffold(
            body: ReminderTimeSheet(
              selectedDate: DateTime(2026, 12, 6),
              nowOverride: now,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1 PM is in the past for 3:00 PM -> hour chip 1 should be disabled
      final hour1Chip = tester.widget<ChoiceChip>(find.byKey(const Key('picker_hour_1')));
      expect(hour1Chip.onSelected, isNull);

      // 6 PM is in the future -> hour chip 6 should be enabled
      final hour6Chip = tester.widget<ChoiceChip>(find.byKey(const Key('picker_hour_6')));
      expect(hour6Chip.onSelected, isNotNull);
    });

    testWidgets('TodoItemRow renders bell and formatted time when remindTime is set',
        (tester) async {
      final todo = Todo(
        id: 't1',
        userId: 'u1',
        title: 'Call advisor',
        scheduledDate: DateTime(2026, 12, 7),
        isCompleted: false,
        createdAt: DateTime(2026, 12, 6),
        remindTime: '18:00',
      );

      await tester.pumpWidget(
        buildTestWidget(
          child: Scaffold(body: TodoItemRow(todo: todo)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('todo_bell_t1')), findsOneWidget);
      expect(find.text('6:00 PM'), findsOneWidget);
    });
  });

  group('Assignment Extra Reminder & Habit Reminder Section', () {
    testWidgets('AssignmentExtraReminderRow shows validation error text',
        (tester) async {
      await tester.pumpWidget(
        buildTestWidget(
          child: Scaffold(
            body: AssignmentExtraReminderRow(
              dueDate: DateTime(2026, 12, 10),
              extraRemindAt: DateTime(2026, 12, 1, 10, 0),
              onChanged: (_) {},
              errorText: 'Pick a future time',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pick a future time'), findsOneWidget);
    });

    testWidgets('HabitReminderSection shows computed times preview and range error',
        (tester) async {
      await tester.pumpWidget(
        buildTestWidget(
          child: Scaffold(
            body: SingleChildScrollView(
              child: HabitReminderSection(
                enabled: true,
                startTime: const TimeOfDay(hour: 10, minute: 0),
                repeatCount: 3,
                untilTime: const TimeOfDay(hour: 14, minute: 0),
                onEnabledChanged: (_) {},
                onStartTimeChanged: (_) {},
                onRepeatCountChanged: (_) {},
                onUntilTimeChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('habit_times_preview')), findsOneWidget);
      expect(find.text('10:00 AM'), findsOneWidget);
      expect(find.text('12:00 PM'), findsOneWidget);
      expect(find.text('2:00 PM'), findsOneWidget);
    });
  });

  group('NotificationsScreen V2 Sections & Responsive Checks', () {
    final sampleHabits = [
      Habit(
        id: 'h1',
        userId: 'u1',
        title: 'Read 20 pages',
        createdAt: DateTime(2026, 12, 1),
        reminderEnabled: true,
        reminderTime: '20:00',
      ),
    ];

    testWidgets('Renders all 4 category sections with no quiet hours',
        (tester) async {
      await tester.pumpWidget(
        buildTestWidget(
          child: const NotificationsScreen(),
          overrides: [
            habitsProvider.overrideWith(() => FakeHabitsNotifier(sampleHabits)),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tasks & Daily Plan'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Academics'), 200);
      expect(find.text('Academics'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Habits'), 200);
      expect(find.text('Habits'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Expenses'), 200);
      expect(find.text('Expenses'), findsOneWidget);
      expect(find.text('Quiet hours'), findsNothing);
    });

    testWidgets('No overflow at 360x640 with text scale 1.3', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestWidget(
          surfaceSize: const Size(360, 640),
          textScale: 1.3,
          child: const NotificationsScreen(),
          overrides: [
            habitsProvider.overrideWith(() => FakeHabitsNotifier(sampleHabits)),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('No overflow at 1280x800 desktop viewport', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestWidget(
          surfaceSize: const Size(1280, 800),
          child: const NotificationsScreen(),
          overrides: [
            habitsProvider.overrideWith(() => FakeHabitsNotifier(sampleHabits)),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
