import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/dimens.dart';
import '../../../core/constants/theme.dart';
import '../../../core/design/app_icons.dart';
import '../../../models/subject.dart';
import '../../../providers/academics_providers.dart';
import '../../notifications/reminder_time_sheet.dart';
import '../widgets/date_picker_chips.dart';

/// Reusable form body for creating an assignment.
/// Shared between `AddAssignmentSheet` and `QuickAddSheet`.
class AssignmentFormBody extends ConsumerWidget {
  final TextEditingController titleController;
  final DateTime dueDate;
  final ValueChanged<DateTime> onDateChanged;
  final String? selectedSubjectId;
  final ValueChanged<String?> onSubjectChanged;
  final DateTime? extraRemindAt;
  final ValueChanged<DateTime?>? onExtraRemindAtChanged;
  final String? extraReminderError;
  final VoidCallback? onSubmit;
  final bool autofocus;

  const AssignmentFormBody({
    super.key,
    required this.titleController,
    required this.dueDate,
    required this.onDateChanged,
    required this.selectedSubjectId,
    required this.onSubjectChanged,
    this.extraRemindAt,
    this.onExtraRemindAtChanged,
    this.extraReminderError,
    this.onSubmit,
    this.autofocus = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final subjectsAsync = ref.watch(subjectsProvider);
    final subjects = subjectsAsync.value ?? [];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title field
        TextField(
          key: const Key('add_assignment_title_field'),
          controller: titleController,
          autofocus: autofocus,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit?.call(),
          autocorrect: false,
          enableSuggestions: false,
          style: TextStyle(fontSize: 14, color: palette.textPrimary),
          decoration: InputDecoration(
            hintText: 'e.g. Research Paper Draft',
            hintStyle: TextStyle(fontSize: 14, color: palette.textMuted),
          ),
        ),
        const SizedBox(height: 16),

        // Subject dropdown
        Text(
          'Subject (Optional)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 8),

        DropdownButtonFormField<String?>(
          key: const Key('assignment_subject_dropdown'),
          initialValue: selectedSubjectId,
          dropdownColor: palette.cardRaised,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: palette.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: palette.border),
            ),
          ),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(
                'No subject',
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
            ),
            ...subjects.map(
              (Subject s) => DropdownMenuItem<String?>(
                value: s.id,
                child: Text(
                  s.name,
                  style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: onSubjectChanged,
        ),
        const SizedBox(height: 16),

        // Due Date Section
        Text(
          'Due Date',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 8),

        DatePickerChips(
          key: const Key('add_assignment_date_picker'),
          selectedDate: dueDate,
          onDateChanged: onDateChanged,
        ),

        if (onExtraRemindAtChanged != null) ...[
          const SizedBox(height: 16),
          AssignmentExtraReminderRow(
            dueDate: dueDate,
            extraRemindAt: extraRemindAt,
            onChanged: onExtraRemindAtChanged!,
            errorText: extraReminderError,
          ),
        ],
      ],
    );
  }
}

/// Optional extra reminder row shared across assignment add & edit forms.
class AssignmentExtraReminderRow extends StatelessWidget {
  final DateTime dueDate;
  final DateTime? extraRemindAt;
  final ValueChanged<DateTime?> onChanged;
  final String? errorText;

  const AssignmentExtraReminderRow({
    super.key,
    required this.dueDate,
    required this.extraRemindAt,
    required this.onChanged,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final currentDate = extraRemindAt != null
        ? DateTime(
            extraRemindAt!.year,
            extraRemindAt!.month,
            extraRemindAt!.day,
          )
        : DateTime(dueDate.year, dueDate.month, dueDate.day);
    final currentTime = extraRemindAt != null
        ? TimeOfDay.fromDateTime(extraRemindAt!)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Extra reminder (Optional)',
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
            ActionChip(
              key: const Key('assignment_extra_date_chip'),
              avatar: Icon(
                AppIcons.calendar,
                size: 14,
                color: palette.textSecondary,
              ),
              label: Text(
                DateFormat('d MMM').format(currentDate),
                style: TextStyle(fontSize: 12, color: palette.textPrimary),
              ),
              backgroundColor: palette.cardRaised,
              side: BorderSide(color: palette.border, width: AppDimens.hairline),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: currentDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 1)),
                  lastDate: DateTime(2100),
                );
                if (picked != null && extraRemindAt != null) {
                  onChanged(
                    DateTime(
                      picked.year,
                      picked.month,
                      picked.day,
                      extraRemindAt!.hour,
                      extraRemindAt!.minute,
                    ),
                  );
                } else if (picked != null) {
                  onChanged(
                    DateTime(picked.year, picked.month, picked.day, 18, 0),
                  );
                }
              },
            ),
            TaskTimeChip(
              selectedTime: currentTime,
              onTap: () async {
                final res = await ReminderTimeSheet.show(
                  context,
                  selectedDate: currentDate,
                  initialTime: currentTime,
                );
                if (res == null) return;
                if (res.cleared || res.time == null) {
                  onChanged(null);
                } else {
                  onChanged(
                    DateTime(
                      currentDate.year,
                      currentDate.month,
                      currentDate.day,
                      res.time!.hour,
                      res.time!.minute,
                    ),
                  );
                }
              },
              onClear: () => onChanged(null),
            ),
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: TextStyle(fontSize: 12, color: palette.danger),
          ),
        ],
      ],
    );
  }
}
