import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/habit_icons.dart';
import '../../../core/constants/theme.dart';
import '../../../core/services/notification_scheduler.dart';
import '../../../models/habit.dart';
import '../../../providers/habits_providers.dart';
import '../../../widgets/motion/pressable_scale.dart';
import '../../../widgets/notifications/habit_reminder_section.dart';
import '../../../widgets/notifications/reminder_time_sheet.dart';
import '../../../widgets/responsive/adaptive_sheet.dart';

/// Modal sheet to create or edit a habit.
/// Includes title field, Repeat frequency chips (Every day vs Choose days),
/// icon picker grid, and reminder shortcut.
class AddHabitSheet extends ConsumerStatefulWidget {
  final Habit? initialHabit;

  const AddHabitSheet({super.key, this.initialHabit});

  static Future<void> show(BuildContext context, {Habit? initialHabit}) {
    return showAdaptiveSheet<void>(
      context: context,
      builder: (ctx) => AddHabitSheet(initialHabit: initialHabit),
    );
  }

  @override
  ConsumerState<AddHabitSheet> createState() => _AddHabitSheetState();
}

class _AddHabitSheetState extends ConsumerState<AddHabitSheet> {
  late final TextEditingController _titleController;
  final _formKey = GlobalKey<FormState>();
  late String _selectedIcon;
  bool _isEveryDay = true;
  late Set<int> _selectedDays; // 1 = Mon .. 7 = Sun
  String? _frequencyError;
  bool _isSubmitting = false;

  late bool _reminderEnabled;
  late TimeOfDay _reminderStartTime;
  late int _reminderRepeatCount;
  late TimeOfDay _reminderUntilTime;

  static const _weekdayLabels = {
    1: 'Mon',
    2: 'Tue',
    3: 'Wed',
    4: 'Thu',
    5: 'Fri',
    6: 'Sat',
    7: 'Sun',
  };

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.initialHabit?.title ?? '',
    );
    _selectedIcon = widget.initialHabit?.icon ?? 'check_circle';

    if (widget.initialHabit?.scheduledDays != null &&
        widget.initialHabit!.scheduledDays!.isNotEmpty &&
        widget.initialHabit!.scheduledDays!.length < 7) {
      _isEveryDay = false;
      _selectedDays = widget.initialHabit!.scheduledDays!.toSet();
    } else {
      _isEveryDay = true;
      _selectedDays = {1, 2, 3, 4, 5, 6, 7};
    }

    _reminderEnabled = widget.initialHabit?.reminderEnabled ?? false;
    _reminderStartTime =
        widget.initialHabit?.effectiveReminderTime ??
        const TimeOfDay(hour: 20, minute: 0);
    _reminderRepeatCount = widget.initialHabit?.reminderRepeatCount ?? 1;
    _reminderUntilTime =
        widget.initialHabit?.reminderUntilTime ??
        const TimeOfDay(hour: 22, minute: 0);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _toggleWeekday(int day) {
    setState(() {
      if (_selectedDays.contains(day)) {
        if (_selectedDays.length > 1) {
          _selectedDays.remove(day);
          _frequencyError = null;
        } else {
          _frequencyError = 'Select at least one day';
        }
      } else {
        _selectedDays.add(day);
        _frequencyError = null;
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_isEveryDay && _selectedDays.isEmpty) {
      setState(() {
        _frequencyError = 'Select at least one day';
      });
      return;
    }

    if (_reminderEnabled && _reminderRepeatCount > 1) {
      final times = NotificationScheduler.computeHabitReminderTimes(
        start: _reminderStartTime,
        repeatCount: _reminderRepeatCount,
        until: _reminderUntilTime,
      );
      if (times == null) return;
    }

    setState(() => _isSubmitting = true);
    final daysList = _isEveryDay ? null : (_selectedDays.toList()..sort());
    final daysPerWeek = _isEveryDay ? 7 : _selectedDays.length;
    final remTimeStr = _reminderEnabled ? formatTimeHHmm(_reminderStartTime) : null;
    final remUntilStr = (_reminderEnabled && _reminderRepeatCount > 1)
        ? formatTimeHHmm(_reminderUntilTime)
        : null;

    try {
      if (widget.initialHabit == null) {
        await ref.read(habitsProvider.notifier).createHabit(
              _titleController.text.trim(),
              icon: _selectedIcon,
              daysPerWeek: daysPerWeek,
              scheduledDays: daysList,
              reminderEnabled: _reminderEnabled,
              reminderTime: remTimeStr,
              reminderRepeatCount: _reminderRepeatCount,
              reminderUntil: remUntilStr,
            );
      } else {
        await ref.read(habitsProvider.notifier).editHabit(
              widget.initialHabit!.id,
              title: _titleController.text.trim(),
              icon: _selectedIcon,
              daysPerWeek: daysPerWeek,
              scheduledDays: daysList,
              reminderEnabled: _reminderEnabled,
              reminderTime: remTimeStr,
              clearReminderTime: !_reminderEnabled,
              reminderRepeatCount: _reminderRepeatCount,
              reminderUntil: remUntilStr,
              clearReminderUntil: !(_reminderEnabled && _reminderRepeatCount > 1),
            );
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save habit: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.initialHabit != null;

    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.all(color: palette.border, width: 1.0),
      ),
      padding: EdgeInsets.only(
        left: 20.0,
        right: 20.0,
        top: 20.0,
        bottom: bottomInset + 20.0,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEditing ? 'Edit Habit' : 'New Habit',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('add_habit_title_field'),
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Habit Title',
                  hintText: 'e.g. Read 20 pages, Meditate, Drink 3L water',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Enter a habit title';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 16),

              // Frequency Repeat Section
              Text(
                'Repeat',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      key: const Key('repeat_every_day_chip'),
                      label: const Center(child: Text('Every day')),
                      selected: _isEveryDay,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _isEveryDay = true;
                            _frequencyError = null;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      key: const Key('repeat_choose_days_chip'),
                      label: const Center(child: Text('Choose days')),
                      selected: !_isEveryDay,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _isEveryDay = false;
                            if (_selectedDays.isEmpty) {
                              _selectedDays = {1, 2, 3, 4, 5};
                            }
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),

              if (!_isEveryDay) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6.0,
                  runSpacing: 6.0,
                  children: [1, 2, 3, 4, 5, 6, 7].map((day) {
                    final isSelected = _selectedDays.contains(day);
                    return FilterChip(
                      key: Key('weekday_chip_$day'),
                      label: Text(_weekdayLabels[day]!),
                      selected: isSelected,
                      onSelected: (_) => _toggleWeekday(day),
                      visualDensity: VisualDensity.compact,
                    );
                  }).toList(),
                ),
                if (_frequencyError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6.0),
                    child: Text(
                      _frequencyError!,
                      style: TextStyle(fontSize: 12, color: palette.danger),
                    ),
                  ),
              ],

              const SizedBox(height: 16),
              Text(
                'Choose Icon',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              // 24 icons grid
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: HabitIcons.allKeys.map((iconKey) {
                  final isSelected = _selectedIcon == iconKey;
                  final iconData = HabitIcons.getIcon(iconKey);

                  return PressableScale(
                    onTap: () => setState(() => _selectedIcon = iconKey),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? palette.accentSoft
                            : palette.cardRaised,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? palette.accent : palette.border,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          iconData,
                          size: 22,
                          color: isSelected
                              ? palette.accent
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),
              // Reminder section
              HabitReminderSection(
                enabled: _reminderEnabled,
                startTime: _reminderStartTime,
                repeatCount: _reminderRepeatCount,
                untilTime: _reminderUntilTime,
                onEnabledChanged: (v) => setState(() => _reminderEnabled = v),
                onStartTimeChanged: (t) =>
                    setState(() => _reminderStartTime = t),
                onRepeatCountChanged: (c) =>
                    setState(() => _reminderRepeatCount = c),
                onUntilTimeChanged: (t) =>
                    setState(() => _reminderUntilTime = t),
              ),

              const SizedBox(height: 16),
              ElevatedButton(
                key: const Key('create_habit_button'),
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.onAccent,
                        ),
                      )
                    : Text(isEditing ? 'Save Changes' : 'Create Habit'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
