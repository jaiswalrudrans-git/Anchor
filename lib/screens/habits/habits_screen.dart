import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/theme.dart';
import '../../core/utils/responsive.dart';
import '../../providers/habits_providers.dart';
import '../../widgets/layout/app_page_header.dart';
import '../../widgets/layout/large_title_header.dart';
import '../../widgets/notifications/notification_hint_banner.dart';
import '../../widgets/responsive/page_container.dart';
import 'widgets/add_habit_sheet.dart';
import 'widgets/habits_overview_tab.dart';
import 'widgets/weekly_report_tab.dart';

/// Habits Screen (Stage 8 Redesign).
/// Features:
/// - Top bar: Habits, New Habit button, Refresh, Profile Avatar
/// - Top segmented toggle: Overview | Weekly Report
/// - Overview Tab: Today strip, Search & Filter, Rich Habit Cards, Insights section
/// - Weekly Report Tab: Retained and restyled
class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  final ScrollController _scrollController = ScrollController();
  int _selectedSegment = 0; // 0: Overview, 1: Weekly Report

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isCompact = Breakpoints.isCompact(context);

    final headerActions = [
      AppHeaderAction(
        buttonKey: const Key('add_habit_button'),
        icon: Icons.add,
        label: 'New Habit',
        onPressed: () => AddHabitSheet.show(context),
      ),
    ];

    Future<void> handleRefresh() async {
      await ref.read(habitsProvider.notifier).refresh();
      await ref.read(habitLogsProvider.notifier).refresh();
    }

    final bodyContent = PageContainer(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Segmented Toggle: Overview | Weekly Report
          Padding(
            padding: const EdgeInsets.only(top: 8.0, bottom: 4.0),
            child: Container(
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: AppTheme.borderRadius8,
                border: Border.all(color: palette.border, width: 1),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildSegmentButton(
                      title: 'Overview',
                      icon: Icons.calendar_view_month_outlined,
                      isSelected: _selectedSegment == 0,
                      onTap: () => setState(() => _selectedSegment = 0),
                      palette: palette,
                    ),
                  ),
                  Container(width: 1, height: 32, color: palette.border),
                  Expanded(
                    child: _buildSegmentButton(
                      title: 'Weekly Report',
                      icon: Icons.bar_chart_outlined,
                      isSelected: _selectedSegment == 1,
                      onTap: () => setState(() => _selectedSegment = 1),
                      palette: palette,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const NotificationHintBanner(
            title: "Turn on reminders so you don't forget habits",
          ),

          // 2. Tab Content
          Expanded(
            child: _selectedSegment == 0
                ? const HabitsOverviewTab()
                : const WeeklyReportTab(),
          ),
        ],
      ),
    );

    if (isCompact) {
      return Scaffold(
        body: NotificationListener<ScrollEndNotification>(
          onNotification: (notification) {
            if (notification.depth == 0) {
              LargeTitleHeader.handleScrollEnd(
                notification,
                _scrollController,
                context: context,
              );
            }
            return false;
          },
          child: NestedScrollView(
            controller: _scrollController,
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              LargeTitleHeader(
                title: 'Habits',
                actions: headerActions,
                onRefresh: handleRefresh,
                refreshKey: const Key('habits_refresh_button'),
                avatarKey: const Key('habits_profile_avatar_button'),
              ),
            ],
            body: SafeArea(
              top: false,
              bottom: false,
              child: bodyContent,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppPageHeader(
        title: 'Habits',
        actions: headerActions,
        onRefresh: handleRefresh,
        refreshKey: const Key('habits_refresh_button'),
        avatarKey: const Key('habits_profile_avatar_button'),
        scrollController: _scrollController,
      ),
      body: bodyContent,
    );
  }

  Widget _buildSegmentButton({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required AppPalette palette,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.borderRadius8,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10.0),
        decoration: BoxDecoration(
          color: isSelected ? palette.selectedFill : Colors.transparent,
          borderRadius: AppTheme.borderRadius8,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? palette.onSelected : palette.textSecondary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected
                      ? palette.onSelected
                      : palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
