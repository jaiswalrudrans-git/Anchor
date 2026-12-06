import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/theme.dart';
import '../../core/services/notification_scheduler.dart';
import '../../core/services/notification_service.dart';
import '../../models/habit.dart';
import '../../models/notification_settings.dart';
import '../../providers/habits_providers.dart';
import '../../providers/notification_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/notifications/habit_reminder_section.dart';
import '../../widgets/notifications/notification_permission_sheet.dart';
import '../../widgets/notifications/reminder_time_sheet.dart';

/// Notifications V2 settings screen.
/// Each reminder category has its own independent switches, times, and test button.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(
      builder: (_) => const NotificationsScreen(),
    );
  }

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _showOemDetails = false;
  bool? _canExactAlarms;

  static const Map<int, String> _weekdayNames = {
    1: 'Monday',
    2: 'Tuesday',
    3: 'Wednesday',
    4: 'Thursday',
    5: 'Friday',
    6: 'Saturday',
    7: 'Sunday',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationPermissionProvider.notifier).checkPermission();
      _refreshExactAlarmStatus();
    });
  }

  Future<void> _refreshExactAlarmStatus() async {
    final service = ref.read(notificationServiceProvider);
    if (!service.isSupportedPlatform) return;
    final can = await service.canScheduleExactNotifications();
    if (mounted) {
      setState(() => _canExactAlarms = can);
    }
  }

  String _formatTimeOfDay(TimeOfDay time) => formatTime12h(time);

  String _timeOfDayToHHmm(TimeOfDay time) => formatTimeHHmm(time);

  Future<void> _pickTime({
    required BuildContext context,
    required TimeOfDay initialTime,
    required ValueChanged<String> onSelected,
  }) async {
    final palette = context.palette;
    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: Theme.of(ctx).colorScheme.copyWith(
              primary: palette.accent,
              onPrimary: palette.onAccent,
              surface: palette.cardRaised,
              onSurface: palette.textPrimary,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (picked != null) {
      onSelected(_timeOfDayToHHmm(picked));
    }
  }

  Future<void> _sendCategoryTest(
    String channelId,
    String title,
    String body,
    String payload,
    int id,
  ) async {
    final palette = context.palette;
    try {
      await ref.read(notificationServiceProvider).showTestNotification(
            channelId: channelId,
            title: title,
            body: body,
            payload: payload,
            id: id,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Test notification sent',
            style: TextStyle(color: palette.onAccent),
          ),
          backgroundColor: palette.accent,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send test notification: $e'),
          backgroundColor: palette.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = ref.watch(notificationSettingsProvider);
    final notifier = ref.read(notificationSettingsProvider.notifier);
    final permStatus = ref.watch(notificationPermissionProvider);
    final habits = ref.watch(habitsProvider).value ?? [];

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.card,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Notifications',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: palette.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(AppDimens.hairline),
          child: Container(
            color: palette.border,
            height: AppDimens.hairline,
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
            children: [
              _buildStatusCard(palette, permStatus),
              const SizedBox(height: 16),

              // Tasks & Daily Plan
              _buildTasksCard(palette, settings, notifier),
              const SizedBox(height: 16),

              // Academics
              _buildAcademicsCard(palette, settings, notifier),
              const SizedBox(height: 16),

              // Habits
              _buildHabitsCard(palette, settings, notifier, habits),
              const SizedBox(height: 16),

              // Expenses
              _buildExpensesCard(palette, settings, notifier),
              const SizedBox(height: 16),

              // Battery & OEM tip
              if (!settings.dismissedBatteryTip)
                _buildBatteryTipCard(palette, notifier),

              // Debug Inspector
              if (kDebugMode) ...[
                const SizedBox(height: 16),
                _buildDebugCard(palette),
              ],

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(
    AppPalette palette,
    NotificationPermissionStatus status,
  ) {
    final bool isGranted = status == NotificationPermissionStatus.granted;
    final bool isSystemOff = status == NotificationPermissionStatus.systemOff;

    String title;
    String subtitle;
    IconData icon;
    Color iconColor;

    if (isGranted) {
      title = 'Reminders are on';
      subtitle = 'Each category fires at its own scheduled time.';
      icon = Icons.check_circle_outline;
      iconColor = palette.success;
    } else if (isSystemOff) {
      title = 'Turned off in system settings';
      subtitle = 'Android notifications are disabled for Anchor.';
      icon = Icons.warning_amber_rounded;
      iconColor = palette.warning;
    } else {
      title = 'Reminders are not set up';
      subtitle = 'Turn on notifications to receive reminders on this device.';
      icon = Icons.notifications_off_outlined;
      iconColor = palette.textSecondary;
    }

    return AppCard(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!kIsWeb && Platform.isAndroid && _canExactAlarms == false) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: palette.warningSoft,
                borderRadius: AppDimens.borderRadiusSm,
              ),
              child: Row(
                children: [
                  Icon(Icons.alarm_off, size: 16, color: palette.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Exact alarms off — timed reminders may arrive a few minutes late.',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('allow_exact_alarms_button'),
                    onPressed: () async {
                      await ref
                          .read(notificationServiceProvider)
                          .requestExactAlarmsPermission();
                      await _refreshExactAlarmStatus();
                    },
                    child: const Text('Allow'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!isGranted) ...[
                if (isSystemOff)
                  ElevatedButton(
                    key: const Key('open_settings_button'),
                    onPressed: () => ref
                        .read(notificationServiceProvider)
                        .openNotificationSettings(),
                    child: const Text('Open settings'),
                  )
                else
                  ElevatedButton(
                    key: const Key('turn_on_button'),
                    onPressed: () => NotificationPermissionSheet.show(context),
                    child: const Text('Turn on'),
                  ),
              ],
              OutlinedButton.icon(
                key: const Key('send_test_notification_button'),
                icon: const Icon(Icons.send_outlined, size: 16),
                label: const Text('Send test notification'),
                onPressed: () => _sendCategoryTest(
                  NotificationService.tasksChannelId,
                  'Test Notification',
                  'Anchor reminders are configured and working properly.',
                  'anchor://home',
                  NotificationScheduler.testNotificationId,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTasksCard(
    AppPalette palette,
    NotificationSettings settings,
    NotificationSettingsNotifier notifier,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            palette,
            icon: Icons.check_circle_outline,
            title: 'Tasks & Daily Plan',
            onTest: () => _sendCategoryTest(
              NotificationService.tasksChannelId,
              'Finish OS Lab 3',
              'Reminder',
              'anchor://home',
              NotificationScheduler.testNotificationId - 1,
            ),
          ),
          const SizedBox(height: 10),
          _buildSwitchRow(
            palette,
            switchKey: const Key('timed_task_reminders_switch'),
            title: 'Timed task reminders',
            subtitle: 'Rings at the time you pick with the task time chip.',
            value: settings.timedTaskRemindersEnabled,
            onChanged: notifier.toggleTimedTaskReminders,
          ),
          _buildSwitchRow(
            palette,
            switchKey: const Key('rollover_alert_switch'),
            title: 'Rollover alert',
            subtitle: 'Includes unfinished tasks carried over from yesterday.',
            value: settings.rolloverAlertEnabled,
            onChanged: notifier.toggleRolloverAlert,
          ),
          _buildSwitchRow(
            palette,
            switchKey: const Key('morning_plan_switch'),
            title: 'Morning plan',
            subtitle: 'Daily task summary and gentle "Plan your day" nudge when empty.',
            value: settings.morningPlanEnabled,
            onChanged: notifier.toggleMorningPlan,
          ),
          if (settings.rolloverAlertEnabled || settings.morningPlanEnabled)
            _buildTimePickerRow(
              palette,
              buttonKey: const Key('morning_time_picker_button'),
              label: 'Morning time',
              timeLabel: _formatTimeOfDay(settings.morningTimeOfDay),
              onTap: () => _pickTime(
                context: context,
                initialTime: settings.morningTimeOfDay,
                onSelected: notifier.setMorningTime,
              ),
            ),
          const Divider(height: 20),
          _buildSwitchRow(
            palette,
            switchKey: const Key('evening_nudge_switch'),
            title: 'Evening nudge',
            subtitle: 'Shows tasks left today; skipped when all are done.',
            value: settings.eveningNudgeEnabled,
            onChanged: notifier.toggleEveningNudge,
          ),
          if (settings.eveningNudgeEnabled)
            _buildTimePickerRow(
              palette,
              buttonKey: const Key('evening_time_picker_button'),
              label: 'Evening time',
              timeLabel: _formatTimeOfDay(settings.eveningTimeOfDay),
              onTap: () => _pickTime(
                context: context,
                initialTime: settings.eveningTimeOfDay,
                onSelected: notifier.setEveningTime,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAcademicsCard(
    AppPalette palette,
    NotificationSettings settings,
    NotificationSettingsNotifier notifier,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            palette,
            icon: Icons.school_outlined,
            title: 'Academics',
            onTest: () => _sendCategoryTest(
              NotificationService.academicChannelId,
              'Assignment due tomorrow: OS Lab 3',
              'Wrap up final touches tonight.',
              'anchor://academics',
              NotificationScheduler.testNotificationId - 2,
            ),
          ),
          const SizedBox(height: 10),
          _buildSwitchRow(
            palette,
            switchKey: const Key('exam_reminders_switch'),
            title: 'Exam reminders',
            subtitle: 'Day before at 8:00 PM and morning of at 8:00 AM',
            value: settings.examRemindersEnabled,
            onChanged: notifier.toggleExamReminders,
          ),
          _buildSwitchRow(
            palette,
            switchKey: const Key('assignment_reminders_switch'),
            title: 'Assignment reminders',
            subtitle:
                'Day before at 8:00 PM, plus an extra reminder you can set on each assignment',
            value: settings.assignmentRemindersEnabled,
            onChanged: notifier.toggleAssignmentReminders,
          ),
          _buildSwitchRow(
            palette,
            switchKey: const Key('overdue_nudge_switch'),
            title: 'Overdue nudge',
            subtitle: 'Remind 1 day after due date at 8:00 AM if incomplete.',
            value: settings.overdueAssignmentNudge,
            onChanged: notifier.toggleOverdueNudge,
          ),
        ],
      ),
    );
  }

  Widget _buildHabitsCard(
    AppPalette palette,
    NotificationSettings settings,
    NotificationSettingsNotifier notifier,
    List<Habit> habits,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            palette,
            icon: Icons.repeat,
            title: 'Habits',
            onTest: () => _sendCategoryTest(
              NotificationService.habitChannelId,
              'Read 20 pages',
              'Time to check in.',
              'anchor://habits',
              NotificationScheduler.testNotificationId - 3,
            ),
          ),
          const SizedBox(height: 10),
          _buildSwitchRow(
            palette,
            switchKey: const Key('habit_reminders_switch'),
            title: 'Habit reminders',
            subtitle: 'Reminders follow each habit\'s scheduled days.',
            value: settings.habitRemindersEnabled,
            onChanged: notifier.toggleHabitReminders,
          ),
          if (settings.habitRemindersEnabled && habits.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('set_same_time_all_habits_button'),
                icon: const Icon(Icons.schedule, size: 15),
                label: const Text('Set same time for all'),
                onPressed: () {
                  _pickTime(
                    context: context,
                    initialTime: const TimeOfDay(hour: 20, minute: 0),
                    onSelected: (timeStr) {
                      ref
                          .read(habitsProvider.notifier)
                          .setSameReminderTimeForAll(timeStr);
                    },
                  );
                },
              ),
            ),
            const Divider(height: 12),
            ...habits.map((habit) {
              final repeatText = habit.reminderRepeatCount > 1
                  ? '${habit.reminderRepeatCount}x (${formatTime12h(habit.effectiveReminderTime)}–${formatTime12h(habit.reminderUntilTime ?? habit.effectiveReminderTime)})'
                  : formatTime12h(habit.effectiveReminderTime);
              return Material(
                color: Colors.transparent,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    habit.title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    habit.reminderEnabled ? repeatText : 'Reminder off',
                    style: TextStyle(fontSize: 12, color: palette.textSecondary),
                  ),
                  trailing: Switch.adaptive(
                    value: habit.reminderEnabled,
                    activeTrackColor: palette.accent,
                    onChanged: (v) {
                      ref.read(habitsProvider.notifier).updateHabitReminder(
                            habit.id,
                            enabled: v,
                            time: habit.reminderTime ?? '20:00',
                            repeatCount: habit.reminderRepeatCount,
                            until: habit.reminderUntil,
                          );
                    },
                  ),
                  onTap: () => _openHabitReminderSheet(habit),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Future<void> _openHabitReminderSheet(Habit habit) async {
    bool enabled = habit.reminderEnabled;
    TimeOfDay start = habit.effectiveReminderTime;
    int repeatCount = habit.reminderRepeatCount;
    TimeOfDay until =
        habit.reminderUntilTime ?? const TimeOfDay(hour: 22, minute: 0);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final palette = ctx.palette;
            final valid = repeatCount == 1 ||
                NotificationScheduler.computeHabitReminderTimes(
                      start: start,
                      repeatCount: repeatCount,
                      until: until,
                    ) !=
                    null;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    habit.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  HabitReminderSection(
                    enabled: enabled,
                    startTime: start,
                    repeatCount: repeatCount,
                    untilTime: until,
                    onEnabledChanged: (v) => setSheetState(() => enabled = v),
                    onStartTimeChanged: (t) => setSheetState(() => start = t),
                    onRepeatCountChanged: (c) =>
                        setSheetState(() => repeatCount = c),
                    onUntilTimeChanged: (t) => setSheetState(() => until = t),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: (!enabled || valid)
                        ? () async {
                            await ref
                                .read(habitsProvider.notifier)
                                .updateHabitReminder(
                                  habit.id,
                                  enabled: enabled,
                                  time: enabled ? formatTimeHHmm(start) : null,
                                  repeatCount: repeatCount,
                                  until: (enabled && repeatCount > 1)
                                      ? formatTimeHHmm(until)
                                      : null,
                                );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          }
                        : null,
                    child: const Text('Save'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildExpensesCard(
    AppPalette palette,
    NotificationSettings settings,
    NotificationSettingsNotifier notifier,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            palette,
            icon: Icons.account_balance_wallet_outlined,
            title: 'Expenses',
            onTest: () => _sendCategoryTest(
              NotificationService.expenseChannelId,
              "Log today's spending",
              'Takes 10 seconds.',
              'anchor://quickadd?type=expense',
              NotificationScheduler.testNotificationId - 4,
            ),
          ),
          const SizedBox(height: 10),
          _buildSwitchRow(
            palette,
            switchKey: const Key('expense_reminder_switch'),
            title: 'Daily reminder',
            subtitle: 'Skipped for today once you log any expense.',
            value: settings.expenseReminderEnabled,
            onChanged: notifier.toggleExpenseReminder,
          ),
          if (settings.expenseReminderEnabled)
            _buildTimePickerRow(
              palette,
              buttonKey: const Key('expense_time_picker_button'),
              label: 'Daily reminder time',
              timeLabel: _formatTimeOfDay(settings.expenseTimeOfDay),
              onTap: () => _pickTime(
                context: context,
                initialTime: settings.expenseTimeOfDay,
                onSelected: notifier.setExpenseTime,
              ),
            ),
          const Divider(height: 20),
          _buildSwitchRow(
            palette,
            switchKey: const Key('weekly_summary_switch'),
            title: 'Weekly spending summary',
            subtitle: 'Shows weekly total, top category, and remaining budget.',
            value: settings.weeklySummaryEnabled,
            onChanged: notifier.toggleWeeklySummary,
          ),
          if (settings.weeklySummaryEnabled) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Summary day',
                      style: TextStyle(fontSize: 13, color: palette.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<int>(
                    key: const Key('weekly_summary_weekday_dropdown'),
                    value: settings.weeklySummaryWeekday,
                    dropdownColor: palette.cardRaised,
                    underline: const SizedBox.shrink(),
                    items: _weekdayNames.entries
                        .map(
                          (e) => DropdownMenuItem<int>(
                            value: e.key,
                            child: Text(
                              e.value,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) notifier.setWeeklySummaryWeekday(v);
                    },
                  ),
                ],
              ),
            ),
            _buildTimePickerRow(
              palette,
              buttonKey: const Key('weekly_summary_time_picker_button'),
              label: 'Summary time',
              timeLabel: _formatTimeOfDay(settings.weeklySummaryTimeOfDay),
              onTap: () => _pickTime(
                context: context,
                initialTime: settings.weeklySummaryTimeOfDay,
                onSelected: notifier.setWeeklySummaryTime,
              ),
            ),
          ],
          const Divider(height: 20),
          _buildSwitchRow(
            palette,
            switchKey: const Key('credit_bill_reminder_switch'),
            title: 'Credit bill reminder',
            subtitle: '2 days before and on bill due day when balance > 0.',
            value: settings.creditBillReminderEnabled,
            onChanged: notifier.toggleCreditBillReminder,
          ),
        ],
      ),
    );
  }

  Widget _buildBatteryTipCard(
    AppPalette palette,
    NotificationSettingsNotifier notifier,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.battery_saver, size: 18, color: palette.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Keep reminders reliable',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, size: 16, color: palette.textMuted),
                onPressed: notifier.dismissBatteryTip,
              ),
            ],
          ),
          Text(
            'If notifications arrive late on your phone, allow Anchor to run unrestricted in battery settings.',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          TextButton(
            onPressed: () => setState(() => _showOemDetails = !_showOemDetails),
            child: Text(_showOemDetails ? 'Hide steps' : 'How to check'),
          ),
          if (_showOemDetails)
            Text(
              'Settings → Apps → Anchor → Battery → Unrestricted.',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
        ],
      ),
    );
  }

  Widget _buildDebugCard(AppPalette palette) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Debug Inspector',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async {
              final pending = await ref
                  .read(notificationServiceProvider)
                  .getPendingNotifications();
              if (!mounted) return;
              showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('Pending (${pending.length})'),
                  content: SizedBox(
                    width: double.maxFinite,
                    height: 300,
                    child: ListView.builder(
                      itemCount: pending.length,
                      itemBuilder: (_, i) {
                        final p = pending[i];
                        return ListTile(
                          dense: true,
                          title: Text('${p.id}: ${p.title}'),
                          subtitle: Text(p.body ?? ''),
                        );
                      },
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
            },
            child: const Text('Inspect pending alarms'),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(
    AppPalette palette, {
    required IconData icon,
    required String title,
    required VoidCallback onTest,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: palette.accent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
        ),
        TextButton(
          onPressed: onTest,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: const Size(0, 30),
          ),
          child: const Text('Send test', style: TextStyle(fontSize: 12)),
        ),
      ],
    );
  }

  Widget _buildSwitchRow(
    AppPalette palette, {
    Key? switchKey,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            key: switchKey,
            value: value,
            activeTrackColor: palette.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildTimePickerRow(
    AppPalette palette, {
    Key? buttonKey,
    required String label,
    required String timeLabel,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            key: buttonKey,
            onPressed: onTap,
            icon: Icon(Icons.schedule, size: 14, color: palette.accent),
            label: Text(
              timeLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              side: BorderSide(color: palette.border),
            ),
          ),
        ],
      ),
    );
  }
}
