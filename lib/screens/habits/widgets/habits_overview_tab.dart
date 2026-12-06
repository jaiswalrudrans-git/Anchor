import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/responsive.dart';
import '../../../models/habit.dart';
import '../../../providers/habits_providers.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/motion/animated_progress_bar.dart';
import '../../../widgets/motion/count_up_text.dart';
import '../../../widgets/motion/fade_slide_in.dart';
import '../../../widgets/skeleton_box.dart';
import 'add_habit_sheet.dart';
import 'habit_card.dart';
import 'monthly_heatmap.dart';
import 'monthly_reality_report_card.dart';

enum HabitFilterOption { all, todoToday, doneToday }

/// Overview tab of the Habits screen (Stage 8 Redesign):
/// 1. Today strip with CountUpText and animated progress bar + all-done pulse
/// 2. Search and filter row (active when >= 4 habits)
/// 3. Section header: Your habits
/// 4. Rich habit cards in creation order (2 columns on >=900dp, 1 column on <900dp)
/// 5. Section header: Insights with Monthly Heatmap and Reality Report
/// 6. Floating dock clearance
class HabitsOverviewTab extends ConsumerStatefulWidget {
  const HabitsOverviewTab({super.key});

  @override
  ConsumerState<HabitsOverviewTab> createState() => _HabitsOverviewTabState();
}

class _HabitsOverviewTabState extends ConsumerState<HabitsOverviewTab>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _searchController;
  Timer? _debounceTimer;
  String _searchQuery = '';
  HabitFilterOption _filterOption = HabitFilterOption.all;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;
  bool _wasAllDone = false;
  bool _hasInitializedAllDone = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _pulseScale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.18), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.18, end: 1.0), weight: 50),
    ]).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() {
          _searchQuery = val.trim().toLowerCase();
        });
      }
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _debounceTimer?.cancel();
    setState(() {
      _searchQuery = '';
    });
  }

  void _checkAllDoneTransition(int doneCount, int totalCount) {
    if (totalCount == 0) return;
    final isAllDone = doneCount == totalCount;

    if (!_hasInitializedAllDone) {
      _hasInitializedAllDone = true;
      _wasAllDone = isAllDone;
      return;
    }

    if (!_wasAllDone && isAllDone) {
      _wasAllDone = true;
      if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
        _pulseController.forward(from: 0.0);
      }
      Haptics.success();
    } else if (!isAllDone) {
      _wasAllDone = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final habitsAsync = ref.watch(habitsProvider);

    return habitsAsync.when(
      loading: () => _buildLoadingSkeleton(palette),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: ErrorState(
            message: 'Error loading habits: $err',
            onRetry: () => ref.read(habitsProvider.notifier).refresh(),
          ),
        ),
      ),
      data: (habits) {
        if (habits.isEmpty) {
          return EmptyState(
            icon: Icons.repeat_outlined,
            title: 'No habits yet',
            message: 'Add one small habit to start your streak.',
            action: OutlinedButton.icon(
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New Habit'),
              onPressed: () => AddHabitSheet.show(context),
            ),
          );
        }

        final logsMap = ref.watch(habitLogsMapProvider);
        final today = AppDateUtils.today();

        // Calculate today's completion count
        int doneCount = 0;
        for (final h in habits) {
          if ((logsMap[h.id] ?? <DateTime>{}).contains(today)) {
            doneCount++;
          }
        }
        final totalCount = habits.length;
        _checkAllDoneTransition(doneCount, totalCount);

        // Filter habits based on search query and filter selection
        final filteredHabits = habits.where((h) {
          final matchesSearch = _searchQuery.isEmpty ||
              h.title.toLowerCase().contains(_searchQuery);
          if (!matchesSearch) return false;

          final isDone = (logsMap[h.id] ?? <DateTime>{}).contains(today);
          switch (_filterOption) {
            case HabitFilterOption.all:
              return true;
            case HabitFilterOption.todoToday:
              return !isDone;
            case HabitFilterOption.doneToday:
              return isDone;
          }
        }).toList();

        final isExpanded = Breakpoints.isExpanded(context);
        final isAllDone = doneCount == totalCount;

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Today strip (AppCard compact)
              AppCard(
                key: const Key('habits_today_strip'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Today',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  DateFormat('EEE, d MMM').format(today),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (isAllDone)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedBuilder(
                              animation: _pulseController,
                              builder: (context, child) {
                                final scale = _pulseController.isAnimating
                                    ? _pulseScale.value
                                    : 1.0;
                                return Transform.scale(
                                  scale: scale,
                                  child: child,
                                );
                              },
                              child: Container(
                                key: const Key('habits_all_done_chip'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.accentSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: palette.accent,
                                    width: 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check,
                                      size: 14,
                                      color: palette.accent,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'All done',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: palette.accent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CountUpText(
                                  value: doneCount,
                                  duration: const Duration(milliseconds: 300),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                Text(
                                  ' / $totalCount done',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: palette.textSecondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AnimatedProgressBar(
                      value: totalCount > 0 ? doneCount / totalCount : 0.0,
                      height: 4.0,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. Search and filter row (shown only when >= 4 habits)
              if (habits.length >= 4) ...[
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: palette.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: palette.border, width: 1.0),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                key: const Key('search_habits_field'),
                                controller: _searchController,
                                onChanged: _onSearchChanged,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: palette.textPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Search habit',
                                  hintStyle: TextStyle(
                                    fontSize: 13,
                                    color: palette.textMuted,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                            if (_searchController.text.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 24,
                                  minHeight: 24,
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: _clearSearch,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Filter popup menu
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.border, width: 1.0),
                      ),
                      child: PopupMenuButton<HabitFilterOption>(
                        key: const Key('habits_filter_menu_button'),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: palette.border, width: 1),
                        ),
                        color: palette.card,
                        initialValue: _filterOption,
                        onSelected: (opt) => setState(() => _filterOption = opt),
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: HabitFilterOption.all,
                            child: Text('All'),
                          ),
                          const PopupMenuItem(
                            value: HabitFilterOption.todoToday,
                            child: Text('To do today'),
                          ),
                          const PopupMenuItem(
                            value: HabitFilterOption.doneToday,
                            child: Text('Done today'),
                          ),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              Icon(
                                Icons.filter_list,
                                size: 18,
                                color: palette.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _filterLabel(_filterOption),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const Icon(Icons.arrow_drop_down, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // 3. Section header: Your habits
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        'Your habits',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.cardRaised,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: palette.border, width: 1),
                        ),
                        child: Text(
                          '${filteredHabits.length}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 4. Habit cards in creation order
              if (filteredHabits.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'No habits match',
                      style: TextStyle(
                        fontSize: 14,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                )
              else if (isExpanded)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Column 1: Even indexed habits
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < filteredHabits.length; i += 2) ...[
                            if (i > 0) const SizedBox(height: 14),
                            _buildHabitCardItem(
                              filteredHabits[i],
                              logsMap,
                              today,
                              i,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Column 2: Odd indexed habits
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 1; i < filteredHabits.length; i += 2) ...[
                            if (i > 1) const SizedBox(height: 14),
                            _buildHabitCardItem(
                              filteredHabits[i],
                              logsMap,
                              today,
                              i,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredHabits.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final habit = filteredHabits[index];
                    return _buildHabitCardItem(habit, logsMap, today, index);
                  },
                ),

              const SizedBox(height: 28),

              // 5. Insights section
              Text(
                'Insights',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 12),
              MonthlyHeatmap(habits: habits),
              const SizedBox(height: 16),
              const MonthlyRealityReportCard(),

              // 6. Dock Clearance
              const SizedBox(height: 100),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHabitCardItem(
    Habit habit,
    Map<String, Set<DateTime>> logsMap,
    DateTime today,
    int index,
  ) {
    final logged = logsMap[habit.id] ?? <DateTime>{};
    final isLoggedToday = logged.contains(today);
    final streak = ref.watch(habitStreakProvider(habit.id));

    return FadeSlideIn(
      index: index.clamp(0, 10),
      child: HabitCard(
        key: ValueKey(habit.id),
        habit: habit,
        isLoggedToday: isLoggedToday,
        streak: streak,
        loggedDates: logged,
      ),
    );
  }

  String _filterLabel(HabitFilterOption opt) {
    switch (opt) {
      case HabitFilterOption.all:
        return 'All';
      case HabitFilterOption.todoToday:
        return 'To do today';
      case HabitFilterOption.doneToday:
        return 'Done today';
    }
  }

  Widget _buildLoadingSkeleton(AppPalette palette) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Skeleton Today strip
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SkeletonBox(
                      width: 120,
                      height: 18,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    SkeletonBox(
                      width: 60,
                      height: 18,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SkeletonBox(
                  height: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Skeleton Cards
          for (int i = 0; i < 2; i++) ...[
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      SkeletonBox(
                        width: 44,
                        height: 44,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(
                              width: 130,
                              height: 16,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            const SizedBox(height: 6),
                            SkeletonBox(
                              width: 80,
                              height: 12,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SkeletonBox(
                          height: 48,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SkeletonBox(
                          height: 48,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SkeletonBox(
                          height: 48,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SkeletonBox(
                    height: 90,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SkeletonBox(
                          height: 44,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SkeletonBox(
                        width: 90,
                        height: 44,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      const SizedBox(width: 8),
                      SkeletonBox(
                        width: 44,
                        height: 44,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}
