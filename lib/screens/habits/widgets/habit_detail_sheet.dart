import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/habit_icons.dart';
import '../../../core/constants/theme.dart';
import '../../../models/habit.dart';
import '../../../providers/habits_providers.dart';
import '../../../widgets/responsive/adaptive_sheet.dart';
import 'habit_heatmap_grid.dart';

/// Comprehensive habit detail sheet showing:
/// - 12-month scrollable heatmap grid
/// - Current streak & Best streak
/// - 30-day & 90-day completion rates
/// - Recent notes list (max 20)
class HabitDetailSheet extends ConsumerWidget {
  final Habit habit;

  const HabitDetailSheet({super.key, required this.habit});

  static Future<void> show(BuildContext context, {required Habit habit}) {
    return showAdaptiveSheet<void>(
      context: context,
      builder: (ctx) => HabitDetailSheet(habit: habit),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final stats = ref.watch(habitCardStatsProvider(habit.id));
    final notes = ref.watch(habitNotesProvider(habit.id));
    final iconData = HabitIcons.getIcon(habit.icon);

    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.all(color: palette.border, width: 1.0),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.accentSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Icon(iconData, size: 22, color: palette.accent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      habit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      habit.goalSummary,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Stat grid
          Row(
            children: [
              Expanded(
                child: _buildDetailTile(
                  label: 'Current streak',
                  value: '${stats.streak}d',
                  caption: 'best: ${stats.bestStreak}d',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildDetailTile(
                  label: 'Last 30 days',
                  value: '${stats.thirtyDayPercent}%',
                  caption: 'consistency',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildDetailTile(
                  label: 'Last 90 days',
                  value: '${stats.ninetyDayPercent}%',
                  caption: 'consistency',
                  palette: palette,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 12-Month Heatmap section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '12-Month Consistency',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${stats.allTimeCompletions} all-time check-ins',
                style: TextStyle(
                  fontSize: 12,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: palette.cardRaised,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border, width: 1),
            ),
            child: HabitHeatmapGrid(
              habit: habit,
              forcedWeeks: 52,
              cellSize: 13.0,
              cellGap: 2.5,
              isInteractive: true,
            ),
          ),
          const SizedBox(height: 20),

          // Recent notes section
          Text(
            'Recent Notes',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          if (notes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'No notes recorded yet for this habit.',
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: notes.take(20).length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final log = notes[index];
                  final dateStr = DateFormat('d MMM yyyy').format(log.logDate);
                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: palette.cardRaised,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: palette.border, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dateStr,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: palette.accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          log.note ?? '',
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailTile({
    required String label,
    required String value,
    required String caption,
    required AppPalette palette,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: palette.cardRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: palette.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
