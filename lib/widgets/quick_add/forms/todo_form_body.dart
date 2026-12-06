import 'package:flutter/material.dart';

import '../../../core/constants/theme.dart';
import '../../notifications/reminder_time_sheet.dart';
import '../widgets/date_picker_chips.dart';

/// Reusable form body for creating a new To-do task.
/// Shared between `AddTodoSheet` and `QuickAddSheet`.
class TodoFormBody extends StatelessWidget {
  final TextEditingController titleController;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;
  final TimeOfDay? selectedTime;
  final ValueChanged<TimeOfDay?>? onTimeChanged;
  final VoidCallback? onSubmit;
  final bool autofocus;

  const TodoFormBody({
    super.key,
    required this.titleController,
    required this.selectedDate,
    required this.onDateChanged,
    this.selectedTime,
    this.onTimeChanged,
    this.onSubmit,
    this.autofocus = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title Input Field
        TextField(
          key: const Key('add_todo_title_field'),
          controller: titleController,
          autofocus: autofocus,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit?.call(),
          autocorrect: false,
          enableSuggestions: false,
          style: TextStyle(fontSize: 14, color: palette.textPrimary),
          decoration: InputDecoration(
            hintText: 'What needs to be done?',
            hintStyle: TextStyle(fontSize: 14, color: palette.textMuted),
          ),
        ),
        const SizedBox(height: 16),

        // Target Date & Optional Reminder Time Section
        Text(
          'Target Date',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 8),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DatePickerChips(
              selectedDate: selectedDate,
              onDateChanged: onDateChanged,
            ),
            if (onTimeChanged != null)
              TaskTimeChip(
                selectedTime: selectedTime,
                onTap: () async {
                  final res = await ReminderTimeSheet.show(
                    context,
                    selectedDate: selectedDate,
                    initialTime: selectedTime,
                  );
                  if (res != null) {
                    onTimeChanged!(res.cleared ? null : res.time);
                  }
                },
                onClear: () => onTimeChanged!(null),
              ),
          ],
        ),
      ],
    );
  }
}
