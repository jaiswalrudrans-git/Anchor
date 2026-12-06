import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/theme.dart';
import '../../core/design/app_icons.dart';
import '../../core/utils/date_utils.dart';
import '../responsive/adaptive_sheet.dart';

/// Result returned by [ReminderTimeSheet.show].
class ReminderTimeResult {
  final TimeOfDay? time;
  final bool cleared;

  const ReminderTimeResult.set(TimeOfDay this.time) : cleared = false;
  const ReminderTimeResult.cleared() : time = null, cleared = true;
}

/// Formats a [TimeOfDay] as e.g. `6:00 PM`.
String formatTime12h(TimeOfDay time) {
  final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
  final minute = time.minute.toString().padLeft(2, '0');
  final period = time.period == DayPeriod.am ? 'AM' : 'PM';
  return '$hour:$minute $period';
}

/// Formats a [TimeOfDay] as `HH:mm` 24-hour string.
String formatTimeHHmm(TimeOfDay time) {
  final h = time.hour.toString().padLeft(2, '0');
  final m = time.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// Parses `HH:mm` into [TimeOfDay].
TimeOfDay? parseTimeHHmm(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final parts = raw.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return null;
  return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
}

/// Adaptive sheet for picking an optional reminder time for a task.
/// For today's date, past times are greyed out and unselectable.
class ReminderTimeSheet extends StatefulWidget {
  final DateTime selectedDate;
  final TimeOfDay? initialTime;
  final DateTime? nowOverride;

  const ReminderTimeSheet({
    super.key,
    required this.selectedDate,
    this.initialTime,
    this.nowOverride,
  });

  static Future<ReminderTimeResult?> show(
    BuildContext context, {
    required DateTime selectedDate,
    TimeOfDay? initialTime,
    DateTime? nowOverride,
  }) {
    return showAdaptiveSheet<ReminderTimeResult>(
      context: context,
      builder: (ctx) => ReminderTimeSheet(
        selectedDate: selectedDate,
        initialTime: initialTime,
        nowOverride: nowOverride,
      ),
    );
  }

  static bool isToday(DateTime date, [DateTime? now]) {
    final current = now ?? DateTime.now();
    return AppDateUtils.dateOnly(date) == AppDateUtils.dateOnly(current);
  }

  static bool isPastForDate(
    DateTime date,
    TimeOfDay time, [
    DateTime? now,
  ]) {
    final current = now ?? DateTime.now();
    if (!isToday(date, current)) return false;
    final candidate = DateTime(
      current.year,
      current.month,
      current.day,
      time.hour,
      time.minute,
    );
    return !candidate.isAfter(current);
  }

  @override
  State<ReminderTimeSheet> createState() => _ReminderTimeSheetState();
}

class _ReminderTimeSheetState extends State<ReminderTimeSheet> {
  late int _hour12; // 1..12
  late int _minute; // 0..59
  late DayPeriod _period;

  DateTime get _now => widget.nowOverride ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTime ?? _defaultInitialTime();
    _hour12 = initial.hourOfPeriod == 0 ? 12 : initial.hourOfPeriod;
    _minute = initial.minute;
    _period = initial.period;
  }

  TimeOfDay _defaultInitialTime() {
    final now = _now;
    if (!ReminderTimeSheet.isToday(widget.selectedDate, now)) {
      return const TimeOfDay(hour: 9, minute: 0);
    }
    final nextHour = now.add(const Duration(hours: 1));
    if (nextHour.day == now.day) {
      return TimeOfDay(hour: nextHour.hour, minute: 0);
    }
    return const TimeOfDay(hour: 23, minute: 55);
  }

  TimeOfDay get _currentSelection {
    final h24 = _period == DayPeriod.am
        ? (_hour12 == 12 ? 0 : _hour12)
        : (_hour12 == 12 ? 12 : _hour12 + 12);
    return TimeOfDay(hour: h24, minute: _minute);
  }

  void _applyTime(TimeOfDay t) {
    setState(() {
      _hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
      _minute = t.minute;
      _period = t.period;
    });
  }

  bool _isHourDisabled(int h12) {
    if (!ReminderTimeSheet.isToday(widget.selectedDate, _now)) return false;
    final h24 = _period == DayPeriod.am
        ? (h12 == 12 ? 0 : h12)
        : (h12 == 12 ? 12 : h12 + 12);
    // Disabled if even :59 of that hour is not after now
    return ReminderTimeSheet.isPastForDate(
      widget.selectedDate,
      TimeOfDay(hour: h24, minute: 59),
      _now,
    );
  }

  bool _isPeriodDisabled(DayPeriod p) {
    if (!ReminderTimeSheet.isToday(widget.selectedDate, _now)) return false;
    if (p == DayPeriod.am) {
      return ReminderTimeSheet.isPastForDate(
        widget.selectedDate,
        const TimeOfDay(hour: 11, minute: 59),
        _now,
      );
    }
    return false;
  }

  bool _isMinuteDisabled(int m) {
    if (!ReminderTimeSheet.isToday(widget.selectedDate, _now)) return false;
    final h24 = _period == DayPeriod.am
        ? (_hour12 == 12 ? 0 : _hour12)
        : (_hour12 == 12 ? 12 : _hour12 + 12);
    return ReminderTimeSheet.isPastForDate(
      widget.selectedDate,
      TimeOfDay(hour: h24, minute: m),
      _now,
    );
  }

  List<({String label, TimeOfDay time})> _quickOptions() {
    final now = _now;
    final in30 = now.add(const Duration(minutes: 30));
    final in60 = now.add(const Duration(hours: 1));
    final candidates = <({String label, TimeOfDay time})>[
      if (!ReminderTimeSheet.isToday(widget.selectedDate, now) ||
          in30.day == now.day)
        (
          label: 'In 30 min',
          time: TimeOfDay(hour: in30.hour, minute: in30.minute),
        ),
      if (!ReminderTimeSheet.isToday(widget.selectedDate, now) ||
          in60.day == now.day)
        (
          label: 'In 1 hour',
          time: TimeOfDay(hour: in60.hour, minute: in60.minute),
        ),
      (label: '6:00 PM', time: const TimeOfDay(hour: 18, minute: 0)),
      (label: '9:00 PM', time: const TimeOfDay(hour: 21, minute: 0)),
    ];

    return candidates
        .where((c) => !ReminderTimeSheet.isPastForDate(widget.selectedDate, c.time, now))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final quick = _quickOptions();
    final current = _currentSelection;
    final isSelectionPast = ReminderTimeSheet.isPastForDate(
      widget.selectedDate,
      current,
      _now,
    );

    const minuteOptions = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55];

    return Container(
      key: const Key('reminder_time_sheet'),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.all(color: palette.border, width: AppDimens.hairline),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Reminder time',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  formatTime12h(current),
                  key: const Key('reminder_selected_time_label'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isSelectionPast ? palette.danger : palette.accent,
                  ),
                ),
              ],
            ),
            if (quick.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: quick.map((opt) {
                  return ActionChip(
                    label: Text(
                      opt.label,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textPrimary,
                      ),
                    ),
                    backgroundColor: palette.cardRaised,
                    side: BorderSide(color: palette.border),
                    onPressed: () {
                      Navigator.of(context)
                          .pop(ReminderTimeResult.set(opt.time));
                    },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),

            // AM / PM toggle
            Row(
              children: [
                Text(
                  'Period',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(width: 12),
                for (final p in [DayPeriod.am, DayPeriod.pm]) ...[
                  Builder(
                    builder: (context) {
                      final disabled = _isPeriodDisabled(p);
                      final selected = _period == p;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(p == DayPeriod.am ? 'AM' : 'PM'),
                          selected: selected,
                          onSelected: disabled
                              ? null
                              : (_) => setState(() => _period = p),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: disabled
                                ? palette.textMuted
                                : (selected
                                      ? palette.onAccent
                                      : palette.textPrimary),
                          ),
                          selectedColor: palette.accent,
                          backgroundColor: palette.cardRaised,
                          disabledColor: palette.cardRaised.withValues(alpha: 0.4),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // Hour selector (1..12)
            Text(
              'Hour',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(12, (idx) {
                final h12 = idx + 1;
                final disabled = _isHourDisabled(h12);
                final selected = _hour12 == h12;
                return SizedBox(
                  width: 44,
                  child: ChoiceChip(
                    key: Key('picker_hour_$h12'),
                    label: Text('$h12'),
                    selected: selected,
                    onSelected: disabled
                        ? null
                        : (_) => setState(() => _hour12 = h12),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: disabled
                          ? palette.textMuted
                          : (selected
                                ? palette.onAccent
                                : palette.textPrimary),
                    ),
                    selectedColor: palette.accent,
                    backgroundColor: palette.cardRaised,
                    disabledColor: palette.cardRaised.withValues(alpha: 0.4),
                    padding: EdgeInsets.zero,
                  ),
                );
              }),
            ),
            const SizedBox(height: 12),

            // Minute selector (5-min intervals)
            Text(
              'Minute',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: minuteOptions.map((m) {
                final disabled = _isMinuteDisabled(m);
                final selected = _minute == m;
                return SizedBox(
                  width: 44,
                  child: ChoiceChip(
                    key: Key('picker_minute_$m'),
                    label: Text(m.toString().padLeft(2, '0')),
                    selected: selected,
                    onSelected: disabled
                        ? null
                        : (_) => _applyTime(
                              TimeOfDay(hour: current.hour, minute: m),
                            ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: disabled
                          ? palette.textMuted
                          : (selected
                                ? palette.onAccent
                                : palette.textPrimary),
                    ),
                    selectedColor: palette.accent,
                    backgroundColor: palette.cardRaised,
                    disabledColor: palette.cardRaised.withValues(alpha: 0.4),
                    padding: EdgeInsets.zero,
                  ),
                );
              }).toList(),
            ),
            if (isSelectionPast) ...[
              const SizedBox(height: 8),
              Text(
                'Pick a future time for today.',
                style: TextStyle(fontSize: 12, color: palette.danger),
              ),
            ],
            const SizedBox(height: 18),

            // Action buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('reminder_no_reminder_button'),
                    onPressed: () {
                      Navigator.of(context)
                          .pop(const ReminderTimeResult.cleared());
                    },
                    child: const Text('No reminder'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    key: const Key('reminder_set_button'),
                    onPressed: isSelectionPast
                        ? null
                        : () {
                            Navigator.of(context)
                                .pop(ReminderTimeResult.set(current));
                          },
                    child: const Text('Set'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Outlined chip displaying either `Add time` or the chosen time with an `x` to clear.
class TaskTimeChip extends StatelessWidget {
  final TimeOfDay? selectedTime;
  final VoidCallback onTap;
  final VoidCallback onClear;

  const TaskTimeChip({
    super.key,
    required this.selectedTime,
    required this.onTap,
    required this.onClear,
  });

  bool get _isDesktop {
    if (kIsWeb) return false;
    try {
      return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasTime = selectedTime != null;

    final chip = InkWell(
      key: const Key('task_time_chip'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: hasTime ? palette.accentSoft : palette.card,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: hasTime
                ? palette.accent.withValues(alpha: 0.4)
                : palette.border,
            width: AppDimens.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              AppIcons.bell,
              size: 12,
              color: hasTime ? palette.accent : palette.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              hasTime ? formatTime12h(selectedTime!) : 'Add time',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: hasTime ? palette.accent : palette.textPrimary,
              ),
            ),
            if (hasTime) ...[
              const SizedBox(width: 4),
              GestureDetector(
                key: const Key('task_time_chip_clear'),
                onTap: onClear,
                child: Icon(
                  AppIcons.close,
                  size: 12,
                  color: palette.accent,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (_isDesktop) {
      return Tooltip(
        message: 'Reminders ring on your phone after it syncs',
        child: chip,
      );
    }
    return chip;
  }
}
