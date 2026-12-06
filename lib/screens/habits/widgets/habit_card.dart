import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/habit_icons.dart';
import '../../../core/constants/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/responsive.dart';
import '../../../models/habit.dart';
import '../../../models/habit_log.dart';
import '../../../providers/habits_providers.dart';
import '../../../providers/notification_providers.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/motion/count_up_text.dart';
import '../../notifications/notifications_screen.dart';
import 'add_habit_sheet.dart';
import 'habit_detail_sheet.dart';
import 'habit_heatmap_grid.dart';
import 'habit_note_sheet.dart';

/// Rich Habit Card (Stage 8 Redesign) featuring:
/// - Header: Icon, name, goal line, optional reminder bell, overflow menu with 4s Undo
/// - Stat tiles: Streak (with flame), This month (completed/target & %), All time
/// - Visual Centerpiece: Contribution-style 7-row habit heatmap grid
/// - Action row: Primary morphing Done button, Add note button, Insights button
class HabitCard extends ConsumerStatefulWidget {
  final Habit habit;
  final bool isLoggedToday;
  final int streak;
  final Set<DateTime> loggedDates;

  const HabitCard({
    super.key,
    required this.habit,
    required this.isLoggedToday,
    required this.streak,
    required this.loggedDates,
  });

  @override
  ConsumerState<HabitCard> createState() => _HabitCardState();
}

class _HabitCardState extends ConsumerState<HabitCard>
    with TickerProviderStateMixin {
  late final AnimationController _bounceController;
  late final Animation<double> _iconBounce;
  late final Animation<double> _iconTilt;

  late final AnimationController _popController;
  late final Animation<double> _popScale;

  late final AnimationController _buttonFillController;
  late final Animation<double> _buttonScale;

  bool _isHovered = false;

  @override
  void initState() {
    super.initState();

    // 1. Icon bounce & tilt motion
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _iconBounce = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -6.0), weight: 40),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 0.0), weight: 60),
    ]).animate(
      CurvedAnimation(parent: _bounceController, curve: Curves.easeInOut),
    );
    _iconTilt = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -0.08), weight: 40),
      TweenSequenceItem(tween: Tween(begin: -0.08, end: 0.0), weight: 60),
    ]).animate(
      CurvedAnimation(parent: _bounceController, curve: Curves.easeInOut),
    );

    // 2. Today heatmap cell pop motion (scale 0.6 -> 1.15 -> 1.0, 450 ms)
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _popScale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.6, end: 1.15), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.15, end: 1.0), weight: 50),
    ]).animate(
      CurvedAnimation(parent: _popController, curve: Curves.easeInOut),
    );

    // 3. Primary Done button fill & overshoot
    _buttonFillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _buttonScale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.94), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.94, end: 1.04), weight: 45),
      TweenSequenceItem(tween: Tween(begin: 1.04, end: 1.0), weight: 30),
    ]).animate(
      CurvedAnimation(parent: _buttonFillController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _bounceController.dispose();
    _popController.dispose();
    _buttonFillController.dispose();
    super.dispose();
  }

  void _onToggleDone() {
    final willLog = !widget.isLoggedToday;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (willLog) {
      if (!reduceMotion) {
        _bounceController.forward(from: 0.0);
        _popController.forward(from: 0.0);
        _buttonFillController.forward(from: 0.0);
      }
      Haptics.light();
    } else {
      if (!reduceMotion) {
        _bounceController.reverse();
        _popController.reset();
        _buttonFillController.reverse();
      }
    }

    ref.read(habitLogsProvider.notifier).toggleToday(widget.habit.id);
  }

  void _handleDelete() {
    final habit = widget.habit;
    final habitsNotifier = ref.read(habitsProvider.notifier);
    final logs = ref.read(habitLogsProvider.notifier).getLogsForHabit(habit.id);
    final messenger = ScaffoldMessenger.of(context);
    final palette = context.palette;

    habitsNotifier.deleteHabit(habit.id);

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Habit "${habit.title}" deleted',
          style: TextStyle(color: palette.textPrimary),
        ),
        duration: const Duration(seconds: 4),
        backgroundColor: palette.cardRaised,
        action: SnackBarAction(
          label: 'Undo',
          textColor: palette.accent,
          onPressed: () {
            habitsNotifier.restoreHabit(habit, logs: logs);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final stats = ref.watch(habitCardStatsProvider(widget.habit.id));
    final notifSettings = ref.watch(notificationSettingsProvider);
    final hasReminder =
        notifSettings.habitRemindersEnabled && widget.habit.reminderEnabled;

    // Today's note check
    final today = AppDateUtils.today();
    final todayLog = ref.watch(habitLogsProvider).value?.firstWhere(
          (l) =>
              l.habitId == widget.habit.id &&
              AppDateUtils.dateOnly(l.logDate) == today,
          orElse: () => HabitLog(
            id: '',
            userId: '',
            habitId: '',
            logDate: today,
          ),
        );
    final hasTodayNote = todayLog?.note != null && todayLog!.note!.trim().isNotEmpty;
    final todayNote = todayLog?.note;

    final isExpanded = Breakpoints.isExpanded(context);
    final iconData = HabitIcons.getIcon(widget.habit.icon);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: _isHovered
              ? palette.textPrimary.withValues(alpha: 0.04)
              : Colors.transparent,
        ),
        child: AppCard(
          key: Key('habit_card_${widget.habit.id}'),
          backgroundColor: palette.card,
          borderColor: palette.border,
          padding: const EdgeInsets.all(16.0),
          onTap: () => HabitDetailSheet.show(context, habit: widget.habit),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Header row
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Icon 44dp with bounce & tilt
                  AnimatedBuilder(
                    animation: _bounceController,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(0, _iconBounce.value),
                        child: Transform.rotate(
                          angle: _iconTilt.value,
                          child: child,
                        ),
                      );
                    },
                    child: Container(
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
                  ),
                  const SizedBox(width: 12),

                  // Habit name + goal line + reminder bell
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.habit.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: widget.isLoggedToday
                                ? palette.textSecondary
                                : palette.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.habit.goalSummary,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: palette.textSecondary,
                                ),
                              ),
                              if (hasReminder) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.notifications_active_outlined,
                                  size: 14,
                                  color: palette.textSecondary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Overflow menu
                  PopupMenuButton<String>(
                    key: Key('habit_overflow_menu_${widget.habit.id}'),
                    icon: Icon(
                      Icons.more_horiz,
                      size: 20,
                      color: palette.textSecondary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: palette.border, width: 1),
                    ),
                    color: palette.card,
                    onSelected: (action) {
                      switch (action) {
                        case 'edit':
                        case 'icon':
                          AddHabitSheet.show(
                            context,
                            initialHabit: widget.habit,
                          );
                          break;
                        case 'reminder':
                          Navigator.of(context).push(
                            NotificationsScreen.route(),
                          );
                          break;
                        case 'delete':
                          _handleDelete();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Edit habit'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'icon',
                        child: Row(
                          children: [
                            Icon(Icons.palette_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Change icon'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'reminder',
                        child: Row(
                          children: [
                            Icon(Icons.notifications_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Reminder'),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: palette.danger,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Delete',
                              style: TextStyle(color: palette.danger),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 2. Stat tiles row (3 equal tiles)
              Row(
                children: [
                  Expanded(
                    child: _buildStatTile(
                      key: Key('habit_streak_tile_${widget.habit.id}'),
                      titleWidget: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            widget.streak >= 1
                                ? Icons.local_fire_department
                                : Icons.remove,
                            size: 16,
                            color: widget.streak >= 1
                                ? palette.accent
                                : palette.textMuted,
                          ),
                          const SizedBox(width: 4),
                          CountUpText(
                            value: widget.streak,
                            duration: const Duration(milliseconds: 300),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      caption: 'day streak',
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatTile(
                      key: Key('habit_month_tile_${widget.habit.id}'),
                      titleWidget: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${stats.thisMonthCompleted}/${stats.thisMonthTarget}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      caption: '${stats.thisMonthPercent}% completed',
                      palette: palette,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatTile(
                      key: Key('habit_alltime_tile_${widget.habit.id}'),
                      titleWidget: CountUpText(
                        value: stats.allTimeCompletions,
                        duration: const Duration(milliseconds: 300),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      caption: 'check-ins',
                      palette: palette,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3. Heatmap Grid (Visual Centerpiece)
              AnimatedBuilder(
                animation: _popController,
                builder: (context, _) {
                  return HabitHeatmapGrid(
                    habit: widget.habit,
                    cellSize: isExpanded ? 16.0 : 14.0,
                    cellGap: 3.0,
                    todayPopScale:
                        _popController.isAnimating ? _popScale.value : 1.0,
                    isInteractive: true,
                  );
                },
              ),
              const SizedBox(height: 16),

              // 4. Action row (3 controls, 44dp height)
              Row(
                children: [
                  // Primary Done button (flex, accent filled or accent-soft done)
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: AnimatedBuilder(
                        animation: _buttonFillController,
                        builder: (context, child) {
                          final scale = _buttonFillController.isAnimating
                              ? _buttonScale.value
                              : 1.0;
                          return Transform.scale(
                            scale: scale,
                            child: child,
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          decoration: BoxDecoration(
                            color: widget.isLoggedToday
                                ? palette.accentSoft
                                : palette.accent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: widget.isLoggedToday
                                  ? palette.accent
                                  : Colors.transparent,
                              width: 1.0,
                            ),
                          ),
                          child: InkWell(
                            key: Key('habit_done_button_${widget.habit.id}'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: _onToggleDone,
                            child: Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check,
                                        size: 18,
                                        color: widget.isLoggedToday
                                            ? palette.accent
                                            : palette.onAccent,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        widget.isLoggedToday ? 'Done' : 'Done',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: widget.isLoggedToday
                                              ? palette.accent
                                              : palette.onAccent,
                                        ),
                                      ),
                                      if (widget.isLoggedToday) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '(Undo)',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: palette.textMuted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Add note / Note button
                  SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      key: Key('habit_note_button_${widget.habit.id}'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.textPrimary,
                        side: BorderSide(
                          color: hasTodayNote ? palette.accent : palette.border,
                          width: hasTodayNote ? 1.5 : 1.0,
                        ),
                        backgroundColor: hasTodayNote
                            ? palette.accentSoft.withValues(alpha: 0.5)
                            : Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: () {
                        HabitNoteSheet.show(
                          context,
                          habit: widget.habit,
                          initialNote: todayNote,
                          wasDoneToday: widget.isLoggedToday,
                        );
                      },
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.edit_note_outlined,
                              size: 18,
                              color: hasTodayNote
                                  ? palette.accent
                                  : palette.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              hasTodayNote ? 'Note' : 'Add note',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: hasTodayNote
                                    ? palette.accent
                                    : palette.textPrimary,
                              ),
                            ),
                            if (hasTodayNote) ...[
                              const SizedBox(width: 6),
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: palette.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Insights icon button (44dp square)
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: OutlinedButton(
                      key: Key('habit_insights_button_${widget.habit.id}'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.textSecondary,
                        side: BorderSide(color: palette.border, width: 1.0),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: () => HabitDetailSheet.show(
                        context,
                        habit: widget.habit,
                      ),
                      child: const Icon(Icons.insights, size: 20),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatTile({
    Key? key,
    required Widget titleWidget,
    required String caption,
    required AppPalette palette,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: palette.cardRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: titleWidget,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              caption,
              style: TextStyle(
                fontSize: 11,
                color: palette.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
