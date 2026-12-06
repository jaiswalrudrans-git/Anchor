import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/dimens.dart';
import '../core/constants/theme.dart';
import '../core/services/exam_cleanup_service.dart';
import '../core/services/expense_reset_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/rollover_service.dart';
import '../core/utils/app_log.dart';
import '../core/utils/responsive.dart';
import '../providers/academics_providers.dart';
import '../providers/expenses_providers.dart';
import '../providers/habits_providers.dart';
import '../providers/home_providers.dart';
import '../providers/notification_providers.dart';
import '../providers/sidebar_provider.dart';
import '../services/deep_link_service.dart';
import '../services/notification_router.dart';
import '../services/widget_sync_service.dart';
import '../widgets/navigation/floating_dock.dart';
import '../widgets/navigation/quick_add_button.dart';
import '../widgets/navigation/side_nav.dart';
import '../widgets/notifications/notification_permission_sheet.dart';
import '../widgets/quick_add/quick_add_sheet.dart';
import 'academics/academics_screen.dart';
import 'expenses/expenses_screen.dart';
import 'habits/habits_screen.dart';
import 'home/home_screen.dart';

class MainNavIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setIndex(int index) {
    state = index;
  }
}

/// Controls active navigation tab index in MainShell:
/// 0 = Home, 1 = Academics, 2 = Expenses, 3 = Habits.
final mainNavIndexProvider = NotifierProvider<MainNavIndexNotifier, int>(() {
  return MainNavIndexNotifier();
});

const List<DockDestination> _navDestinations = [
  DockDestination(
    label: 'Home',
    icon: Icons.check_box_outlined,
    selectedIcon: Icons.check_box,
    key: Key('nav_tab_home'),
  ),
  DockDestination(
    label: 'Academics',
    icon: Icons.school_outlined,
    selectedIcon: Icons.school,
    key: Key('nav_tab_academics'),
  ),
  DockDestination(
    label: 'Expenses',
    icon: Icons.account_balance_wallet_outlined,
    selectedIcon: Icons.account_balance_wallet,
    key: Key('nav_tab_expenses'),
  ),
  DockDestination(
    label: 'Habits',
    icon: Icons.repeat_outlined,
    selectedIcon: Icons.repeat,
    key: Key('nav_tab_habits'),
  ),
];

/// Root navigation shell for the authenticated application.
/// Stage 2C: Floating Dock Footer (pop-out tabs + separate round plus).
/// - compact (< 600 dp): floating dock with gliding notch & pop-out bubble + separate Quick Add button
/// - medium & expanded (>= 600 dp): floating rounded NavigationRail with sliding bubble & leading Quick Add
/// Desktop shortcut: Ctrl+N triggers Quick Add.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  static const List<Widget> _screens = [
    HomeScreen(),
    AcademicsScreen(),
    ExpensesScreen(),
    HabitsScreen(),
  ];

  bool _isQuickAddOpen = false;
  final DeepLinkService _deepLinkService = DeepLinkService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _deepLinkService.init(contextGetter: () => context, ref: ref);

    // Initialize notification response handling and cold-start check
    final notifService = ref.read(notificationServiceProvider);
    notifService.initialize(
      onResponse: (response) async {
        if (response.actionId == 'mark_done' || response.actionId == 'snooze') {
          await NotificationService.handleActionResponse(response);
          if (response.actionId == 'mark_done' && mounted) {
            await ref.read(todosProvider.notifier).refreshTodos();
            await ref.read(habitLogsProvider.notifier).refresh();
            ref.read(notificationDebouncedSyncProvider)();
          }
          return;
        }
        NotificationRouter.handlePayload(
          payload: response.payload,
          contextGetter: () => context,
          ref: ref,
        );
      },
    );

    notifService.getLaunchDetails().then((details) {
      if (details != null &&
          details.didNotificationLaunchApp &&
          details.notificationResponse?.payload != null) {
        NotificationRouter.handlePayload(
          payload: details.notificationResponse!.payload,
          contextGetter: () => context,
          ref: ref,
        );
      }
    });

    // Run rollover engine, past exam cleanup, and load sidebar state on launch
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _triggerBackgroundSync();
      ref.read(sidebarCollapsedProvider.notifier).init();
      ref.read(widgetSyncServiceProvider).replayPendingOperations(ref);
      ref.read(widgetSyncServiceProvider).syncNow(ref);

      // Check notification permission flow and timezone synchronization
      ref.read(notificationPermissionProvider.notifier).shouldShowPrePermissionSheet().then((shouldShow) {
        if (shouldShow && mounted) {
          NotificationPermissionSheet.show(context);
        }
      });
      ref.read(notificationPermissionProvider.notifier).checkPermission();
      ref.read(notificationServiceProvider).checkTimezoneChanged();
      ref.read(notificationDebouncedSyncProvider)();
    });
  }

  @override
  void dispose() {
    _deepLinkService.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _triggerBackgroundSync();
      ref.read(widgetSyncServiceProvider).replayPendingOperations(ref);
      ref.read(widgetSyncServiceProvider).syncNow(ref);
      ref.read(notificationPermissionProvider.notifier).checkPermission();
      ref.read(notificationServiceProvider).checkTimezoneChanged();
      ref.read(notificationDebouncedSyncProvider)();
    } else if (state == AppLifecycleState.paused) {
      ref.read(widgetSyncServiceProvider).syncNow(ref);
    }
  }

  Future<void> _triggerBackgroundSync() async {
    try {
      await ref.read(rolloverServiceProvider).runRollover();
      await ref.read(examCleanupServiceProvider).runCleanup();
      await ref.read(expenseResetServiceProvider).runMonthlyReset();
      if (mounted) {
        await ref.read(todosProvider.notifier).refreshTodos();
        await ref.read(academicItemsProvider.notifier).refresh();
        await ref.read(expenseSettingsProvider.notifier).refreshSettings();
        await ref.read(allTransactionsProvider.notifier).refresh();
        await ref.read(monthSummariesProvider.notifier).refresh();
        await ref.read(habitsProvider.notifier).refresh();
        await _migratePendingHabitConfigsIfNeeded();
        await ref.read(habitLogsProvider.notifier).refresh();
        ref.read(widgetSyncServiceProvider).syncNow(ref);
        ref.read(notificationDebouncedSyncProvider)();
      }
    } catch (e) {
      AppLog.e('MainShell: error running background sync', e);
    }
  }

  Future<void> _migratePendingHabitConfigsIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(NotificationService.v2PendingHabitMigrationKey);
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final habits = ref.read(habitsProvider).value ?? [];
      for (final habit in habits) {
        final cfg = map[habit.id];
        if (cfg is Map<String, dynamic>) {
          final enabled = cfg['enabled'] as bool? ?? false;
          final time = cfg['time'] as String? ?? '20:00';
          await ref.read(habitsProvider.notifier).updateHabitReminder(
            habit.id,
            enabled: enabled,
            time: time,
            repeatCount: 1,
          );
        }
      }
      await prefs.remove(NotificationService.v2PendingHabitMigrationKey);
    } catch (e) {
      AppLog.e('MainShell: _migratePendingHabitConfigsIfNeeded error', e);
    }
  }

  Future<void> _openQuickAdd() async {
    if (_isQuickAddOpen) return;
    setState(() => _isQuickAddOpen = true);
    try {
      await QuickAddSheet.show(context);
    } finally {
      if (mounted) {
        setState(() => _isQuickAddOpen = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final currentIndex = ref.watch(mainNavIndexProvider);
    final isSidebarCollapsed = ref.watch(sidebarCollapsedProvider);

    // Keep home screen widgets synchronized with app state changes
    final syncService = ref.read(widgetSyncServiceProvider);
    ref.listen(todaysTodosProvider, (prev, next) => syncService.scheduleSync(ref));
    ref.listen(academicItemsProvider, (prev, next) => syncService.scheduleSync(ref));
    ref.listen(currentMonthSpentProvider, (prev, next) => syncService.scheduleSync(ref));
    ref.listen(habitsProvider, (prev, next) => syncService.scheduleSync(ref));
    ref.listen(habitLogsProvider, (prev, next) => syncService.scheduleSync(ref));
    ref.listen(themeControllerProvider, (prev, next) => syncService.scheduleSync(ref));

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            _openQuickAdd,
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            ref.read(mainNavIndexProvider.notifier).setIndex(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            ref.read(mainNavIndexProvider.notifier).setIndex(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            ref.read(mainNavIndexProvider.notifier).setIndex(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            ref.read(mainNavIndexProvider.notifier).setIndex(3),
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () {
          final isExpanded = Breakpoints.isExpanded(context);
          if (isExpanded) {
            ref.read(sidebarCollapsedProvider.notifier).toggle();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sizeClass = Breakpoints.fromWidth(constraints.maxWidth);

            if (sizeClass != SizeClass.compact) {
              final isExpanded = sizeClass == SizeClass.expanded;

              return Scaffold(
                backgroundColor: palette.background,
                body: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SideNav(
                      destinations: _navDestinations,
                      selectedIndex: currentIndex,
                      onSelected: (index) {
                        ref.read(mainNavIndexProvider.notifier).setIndex(index);
                      },
                      onQuickAdd: _openQuickAdd,
                      isQuickAddOpen: _isQuickAddOpen,
                      isCollapsed: isSidebarCollapsed,
                      onToggleCollapse: () {
                        ref.read(sidebarCollapsedProvider.notifier).toggle();
                      },
                      canCollapse: isExpanded,
                    ),
                    Expanded(
                      child: IndexedStack(
                        index: currentIndex,
                        children: _screens,
                      ),
                    ),
                  ],
                ),
              );
            }

            final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
            final safeBottom = MediaQuery.paddingOf(context).bottom;

            return Scaffold(
              backgroundColor: palette.background,
              resizeToAvoidBottomInset: false,
              body: Stack(
                children: [
                  // Page content with IndexedStack
                  Positioned.fill(
                    child: IndexedStack(
                      index: currentIndex,
                      children: _screens,
                    ),
                  ),

                  // Floating Dock + Quick Add Button pinned to bottom
                  Positioned(
                    left: AppDimens.dockMarginHorizontal,
                    right: AppDimens.dockMarginHorizontal,
                    bottom: AppDimens.dockBottomOffset + safeBottom,
                    child: AnimatedSlide(
                      offset: isKeyboardOpen
                          ? const Offset(0, 2.5)
                          : Offset.zero,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: FloatingDock(
                              destinations: _navDestinations,
                              selectedIndex: currentIndex,
                              onSelected: (idx) {
                                ref
                                    .read(mainNavIndexProvider.notifier)
                                    .setIndex(idx);
                              },
                            ),
                          ),
                          const SizedBox(width: AppDimens.dockGap),
                          QuickAddButton(
                            onPressed: _openQuickAdd,
                            isOpen: _isQuickAddOpen,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
