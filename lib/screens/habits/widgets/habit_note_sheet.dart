import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../models/habit.dart';
import '../../../providers/habits_providers.dart';
import '../../../widgets/responsive/adaptive_sheet.dart';

/// Small adaptive sheet to add or edit today's note for a habit.
/// Saving a note on an uncompleted habit automatically marks it done today.
class HabitNoteSheet extends ConsumerStatefulWidget {
  final Habit habit;
  final String? initialNote;
  final bool wasDoneToday;

  const HabitNoteSheet({
    super.key,
    required this.habit,
    this.initialNote,
    required this.wasDoneToday,
  });

  static Future<void> show(
    BuildContext context, {
    required Habit habit,
    String? initialNote,
    required bool wasDoneToday,
  }) {
    return showAdaptiveSheet<void>(
      context: context,
      builder: (ctx) => HabitNoteSheet(
        habit: habit,
        initialNote: initialNote,
        wasDoneToday: wasDoneToday,
      ),
    );
  }

  @override
  ConsumerState<HabitNoteSheet> createState() => _HabitNoteSheetState();
}

class _HabitNoteSheetState extends ConsumerState<HabitNoteSheet> {
  late final TextEditingController _noteController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.initialNote ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveNote() async {
    final text = _noteController.text.trim();
    if (text.length > 280) return;

    setState(() => _isSaving = true);
    final today = AppDateUtils.today();

    try {
      await ref
          .read(habitLogsProvider.notifier)
          .setNote(widget.habit.id, today, text);

      if (mounted) {
        Navigator.of(context).pop();
        final messenger = ScaffoldMessenger.of(context);
        messenger.clearSnackBars();
        if (!widget.wasDoneToday) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Marked done with a note'),
              duration: Duration(seconds: 3),
            ),
          );
        } else {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Note updated'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save note: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Note for ${widget.habit.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('habit_note_text_field'),
            controller: _noteController,
            autofocus: true,
            maxLines: 4,
            maxLength: 280,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Add context, thoughts, or reflections for today...',
              hintStyle: TextStyle(color: palette.textMuted),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: palette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: palette.accent, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            key: const Key('save_habit_note_button'),
            icon: const Icon(Icons.check, size: 18),
            label: _isSaving
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.onAccent,
                    ),
                  )
                : const Text('Save Note'),
            onPressed: _isSaving ? null : _saveNote,
          ),
        ],
      ),
    );
  }
}
