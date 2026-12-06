import 'package:flutter/material.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/theme.dart';
import '../../core/design/app_icons.dart';
import '../../core/services/notification_scheduler.dart';
import 'reminder_time_sheet.dart';

/// Reusable habit reminder configuration section:
/// - `Remind me` switch
/// - Start time picker (default 8:00 PM)
/// - Repeat count (`Once`, `2`, `3`, `4`, `5`, `6`)
/// - `Until` time picker when repeat > 1
/// - Live preview of evenly spaced times as chips
class HabitReminderSection extends StatelessWidget {
  final bool enabled;
  final TimeOfDay startTime;
  final int repeatCount;
  final TimeOfDay untilTime;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<TimeOfDay> onStartTimeChanged;
  final ValueChanged<int> onRepeatCountChanged;
  final ValueChanged<TimeOfDay> onUntilTimeChanged;

  const HabitReminderSection({
    super.key,
    required this.enabled,
    required this.startTime,
    required this.repeatCount,
    required this.untilTime,
    required this.onEnabledChanged,
    required this.onStartTimeChanged,
    required this.onRepeatCountChanged,
    required this.onUntilTimeChanged,
  });

  Future<void> _pickTime(
    BuildContext context,
    TimeOfDay initial,
    ValueChanged<TimeOfDay> onPicked,
  ) async {
    final palette = context.palette;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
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
      onPicked(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final computedTimes = NotificationScheduler.computeHabitReminderTimes(
      start: startTime,
      repeatCount: repeatCount,
      until: repeatCount > 1 ? untilTime : null,
    );
    final isInvalidRange = enabled && repeatCount > 1 && computedTimes == null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.cardRaised,
        borderRadius: AppDimens.borderRadiusSm,
        border: Border.all(color: palette.border, width: AppDimens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    AppIcons.bell,
                    size: AppIcons.size18,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Remind me',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
              Switch.adaptive(
                key: const Key('habit_reminder_switch'),
                value: enabled,
                activeTrackColor: palette.accent,
                onChanged: onEnabledChanged,
              ),
            ],
          ),
          if (enabled) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ActionChip(
                  key: const Key('habit_start_time_chip'),
                  avatar: Icon(
                    AppIcons.clock,
                    size: 14,
                    color: palette.accent,
                  ),
                  label: Text(
                    repeatCount > 1
                        ? 'From ${formatTime12h(startTime)}'
                        : formatTime12h(startTime),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  backgroundColor: palette.card,
                  side: BorderSide(color: palette.border),
                  onPressed: () =>
                      _pickTime(context, startTime, onStartTimeChanged),
                ),
                if (repeatCount > 1)
                  ActionChip(
                    key: const Key('habit_until_time_chip'),
                    avatar: Icon(
                      AppIcons.clock,
                      size: 14,
                      color: palette.textSecondary,
                    ),
                    label: Text(
                      'Until ${formatTime12h(untilTime)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    backgroundColor: palette.card,
                    side: BorderSide(color: palette.border),
                    onPressed: () =>
                        _pickTime(context, untilTime, onUntilTimeChanged),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Repeat per day',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [1, 2, 3, 4, 5, 6].map((count) {
                final selected = repeatCount == count;
                return ChoiceChip(
                  key: Key('habit_repeat_chip_$count'),
                  label: Text(count == 1 ? 'Once' : '$count'),
                  selected: selected,
                  onSelected: (_) => onRepeatCountChanged(count),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? palette.onAccent : palette.textPrimary,
                  ),
                  selectedColor: palette.accent,
                  backgroundColor: palette.card,
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
            if (isInvalidRange) ...[
              const SizedBox(height: 8),
              Text(
                'Pick an Until time at least ${(repeatCount - 1) * 30} min after start.',
                key: const Key('habit_reminder_range_error'),
                style: TextStyle(fontSize: 12, color: palette.danger),
              ),
            ] else if (repeatCount > 1 && computedTimes != null) ...[
              const SizedBox(height: 10),
              Text(
                'Reminder times',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                key: const Key('habit_times_preview'),
                spacing: 6,
                runSpacing: 6,
                children: computedTimes.map((t) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.3),
                        width: AppDimens.hairline,
                      ),
                    ),
                    child: Text(
                      formatTime12h(t),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.accent,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
