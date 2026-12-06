import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/theme.dart';
import '../../core/services/expense_reset_service.dart';
import '../../core/utils/app_log.dart';
import '../../core/utils/responsive.dart';
import '../../providers/expenses_providers.dart';
import '../../widgets/layout/app_page_header.dart';
import '../../widgets/layout/large_title_header.dart';
import '../../widgets/notifications/notification_hint_banner.dart';
import '../../widgets/responsive/page_container.dart';
import 'widgets/add_transaction_sheet.dart';
import 'widgets/expenses_history_tab.dart';
import 'widgets/goals_sheet.dart';
import 'widgets/monthly_ledger_tab.dart';
import 'widgets/wallet_deck.dart';

/// Redesigned Expenses screen:
/// - Shared AppPageHeader with accent-filled + Log button (collapsing on narrow headers)
/// - Wallet-style deck of 4 stacked cards (This month, Today, Categories, Goal)
/// - Savings goals ("dream buys") system with manual allocation and atomic moves
/// - Amount-first smart logging with category guessing and recent chips
/// - Simplified itemized ledger with swipe/hover delete and undo
/// - Permanent closed months history with snapshot drill-down
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  final ScrollController _scrollController = ScrollController();
  int _selectedSegment = 0; // 0 = Ledger, 1 = History

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _runRolloverAndRefresh();
    });
  }

  Future<void> _runRolloverAndRefresh() async {
    try {
      await ref.read(expenseResetServiceProvider).runMonthlyReset();
      if (mounted) {
        await ref.read(expenseSettingsProvider.notifier).refreshSettings();
        await ref.read(creditSettingsProvider.notifier).refresh();
        await ref.read(savingsGoalsProvider.notifier).refresh();
        await ref.read(allTransactionsProvider.notifier).refresh();
        await ref.read(monthSummariesProvider.notifier).refresh();
      }
    } catch (e) {
      AppLog.e('ExpensesScreen: error during rollover/refresh', e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    // Bottom padding for PageContainer (dock clearance handled in scrollable ledger)
    const bottomPadding = 12.0;

    final isCurrent = ref.watch(isCurrentMonthSelectedProvider);
    final isCompact = Breakpoints.isCompact(context);

    final headerActions = [
      if (isCurrent)
        AppHeaderAction(
          key: const Key('add_transaction_button'),
          icon: Icons.add,
          label: 'Log',
          filled: true,
          onPressed: () => AddTransactionSheet.show(context),
        ),
    ];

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
                title: 'Expenses',
                onRefresh: _runRolloverAndRefresh,
                refreshKey: const Key('expenses_refresh_button'),
                actions: headerActions,
              ),
            ],
            body: SafeArea(
              top: false,
              bottom: false,
              child: PageContainer(
                padding: const EdgeInsets.only(
                  left: 16.0,
                  right: 16.0,
                  top: 8.0,
                  bottom: bottomPadding,
                ),
                child: _buildSingleColumnLayout(context, palette, false),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppPageHeader(
        title: 'Expenses',
        onRefresh: _runRolloverAndRefresh,
        refreshKey: const Key('expenses_refresh_button'),
        actions: headerActions,
        scrollController: _scrollController,
      ),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isExpanded = width >= 900;
            final isMedium = width >= 600 && width < 900;

            return PageContainer(
              padding: const EdgeInsets.only(
                left: 16.0,
                right: 16.0,
                top: 8.0,
                bottom: bottomPadding,
              ),
              child: isExpanded
                  ? _buildTwoColumnLayout(context, palette)
                  : _buildSingleColumnLayout(context, palette, isMedium),
            );
          },
        ),
      ),
    );
  }

  /// Expanded layout (>= 900 dp): 2 columns
  /// Left: Wallet deck, dots, and Goals shortcut button
  /// Right: Segmented toggle, Month selector, and Ledger/History
  Widget _buildTwoColumnLayout(BuildContext context, AppPalette palette) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Column: Deck + Goals shortcut
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const WalletDeck(),
              const SizedBox(height: 12.0),
              OutlinedButton.icon(
                key: const Key('desktop_goals_button'),
                onPressed: () => GoalsSheet.show(context),
                icon: const Icon(Icons.savings_outlined, size: 18),
                label: const Text('Goals'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.textPrimary,
                  side: BorderSide(color: palette.border, width: 1.0),
                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 24.0),

        // Right Column: Segmented Toggle + Ledger/History
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSegmentedToggle(palette),
              const SizedBox(height: 12.0),
              Expanded(
                child: _buildActiveTabContent(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Compact (< 600 dp) and Medium (600..899 dp) single-column layout
  Widget _buildSingleColumnLayout(
    BuildContext context,
    AppPalette palette,
    bool isMedium,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NotificationHintBanner(
          title: "Turn on reminders so you don't forget to log expenses",
        ),
        const SizedBox(height: 4.0),

        // Wallet Deck (centered with max width 480 on medium)
        if (isMedium)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480.0),
              child: const WalletDeck(),
            ),
          )
        else
          const WalletDeck(),

        const SizedBox(height: 12.0),

        // Segmented control: Ledger | History
        _buildSegmentedToggle(palette),
        const SizedBox(height: 8.0),

        // Main Tab Content: Ledger or History with 200 ms cross-fade
        Expanded(
          child: _buildActiveTabContent(),
        ),
      ],
    );
  }

  Widget _buildSegmentedToggle(AppPalette palette) {
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: AppDimens.borderRadiusSm,
        border: Border.all(
          color: palette.border,
          width: AppDimens.hairline,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildSegmentButton(
              title: 'Ledger',
              icon: Icons.receipt_long_outlined,
              isSelected: _selectedSegment == 0,
              onTap: () => setState(() => _selectedSegment = 0),
              palette: palette,
            ),
          ),
          Container(width: 1, height: 28, color: palette.border),
          Expanded(
            child: _buildSegmentButton(
              title: 'History',
              icon: Icons.history_outlined,
              isSelected: _selectedSegment == 1,
              onTap: () => setState(() => _selectedSegment = 1),
              palette: palette,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTabContent() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _selectedSegment == 0
          ? const MonthlyLedgerTab(
              key: ValueKey('monthly_ledger_view'),
            )
          : ExpensesHistoryTab(
              key: const ValueKey('expenses_history_view'),
              onMonthTapped: (monthKey) {
                setState(() => _selectedSegment = 0);
              },
            ),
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
      borderRadius: AppDimens.borderRadiusSm,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        decoration: BoxDecoration(
          color: isSelected ? palette.selectedFill : Colors.transparent,
          borderRadius: AppDimens.borderRadiusSm,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? palette.onSelected : palette.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? palette.onSelected : palette.textSecondary,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
