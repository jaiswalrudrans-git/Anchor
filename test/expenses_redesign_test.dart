import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anchor/core/constants/theme.dart';
import 'package:anchor/core/services/expense_reset_service.dart';
import 'package:anchor/core/utils/category_guesser.dart';
import 'package:anchor/core/utils/money_format.dart';
import 'package:anchor/core/utils/recent_items_helper.dart';
import 'package:anchor/models/expense_settings.dart';
import 'package:anchor/models/expense_transaction.dart';
import 'package:anchor/models/savings_goal.dart';
import 'package:anchor/providers/expenses_providers.dart';
import 'package:anchor/screens/expenses/expenses_screen.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/categories_card.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/credit_card.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/goal_card.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/this_month_card.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/today_card.dart';
import 'package:anchor/screens/expenses/widgets/wallet_deck.dart';

class FakeExpenseResetService extends ExpenseResetService {
  @override
  Future<void> runMonthlyReset() async {}
}

class TestExpenseSettingsNotifier extends ExpenseSettingsNotifier {
  final ExpenseSettings? _current;
  TestExpenseSettingsNotifier(this._current);

  @override
  Future<ExpenseSettings?> build() async => _current;
}

class TestAllTransactionsNotifier extends AllTransactionsNotifier {
  final List<ExpenseTransaction> _txs;
  TestAllTransactionsNotifier(this._txs);

  @override
  Future<List<ExpenseTransaction>> build() async => _txs;
}

class TestSavingsGoalsNotifier extends SavingsGoalsNotifier {
  final List<SavingsGoal> _goals;
  TestSavingsGoalsNotifier(this._goals);

  @override
  Future<List<SavingsGoal>> build() async => _goals;
}

void main() {
  group('MoneyFormat Unit Tests', () {
    test('formatCompact handles values below 1k, thousands (k), lakhs (L), and crores (Cr)', () {
      expect(MoneyFormat.formatCompact(0), '₹0');
      expect(MoneyFormat.formatCompact(500), '₹500');
      expect(MoneyFormat.formatCompact(999), '₹999');
      expect(MoneyFormat.formatCompact(1000), '₹1k');
      expect(MoneyFormat.formatCompact(1500), '₹1.5k');
      expect(MoneyFormat.formatCompact(12000), '₹12k');
      expect(MoneyFormat.formatCompact(99999), '₹100k');
      expect(MoneyFormat.formatCompact(100000), '₹1L');
      expect(MoneyFormat.formatCompact(150000), '₹1.5L');
      expect(MoneyFormat.formatCompact(2500000), '₹25L');
      expect(MoneyFormat.formatCompact(10000000), '₹1Cr');
      expect(MoneyFormat.formatCompact(25000000), '₹2.5Cr');
    });

    test('formatIndianString correctly places Indian digit commas', () {
      expect(MoneyFormat.formatIndianString('100'), '100');
      expect(MoneyFormat.formatIndianString('1000'), '1,000');
      expect(MoneyFormat.formatIndianString('10000'), '10,000');
      expect(MoneyFormat.formatIndianString('100000'), '1,00,000');
      expect(MoneyFormat.formatIndianString('10000000'), '1,00,00,000');
    });

    test('IndianGroupingInputFormatter formats text value with commas', () {
      final formatter = IndianGroupingInputFormatter();
      const oldValue = TextEditingValue(text: '');
      const newValue = TextEditingValue(text: '100000');
      final result = formatter.formatEditUpdate(oldValue, newValue);
      expect(result.text, '1,00,000');
    });
  });

  group('CategoryGuesser Smart Logic Tests', () {
    final history = [
      ExpenseTransaction(
        id: 'h-1',
        userId: 'u',
        title: 'Starbucks Frappuccino',
        category: 'Food',
        amount: 350.0,
        txType: 'spent',
        txDate: DateTime.now().subtract(const Duration(days: 2)),
      ),
      ExpenseTransaction(
        id: 'h-2',
        userId: 'u',
        title: 'Chemistry Lab Manual',
        category: 'College/Study',
        amount: 250.0,
        txType: 'spent',
        txDate: DateTime.now().subtract(const Duration(days: 5)),
      ),
    ];

    test('history exact match takes precedence over keyword map', () {
      final result = CategoryGuesser.guess(
        title: 'starbucks frappuccino',
        history: history,
      );
      expect(result.category, 'Food');
      expect(result.isAuto, isTrue);
    });

    test('keyword dictionary match for common Indian items', () {
      final result1 = CategoryGuesser.guess(title: 'chai', history: history);
      expect(result1.category, 'Food');
      expect(result1.isAuto, isTrue);

      final result2 = CategoryGuesser.guess(title: 'metro pass', history: history);
      expect(result2.category, 'Travel');
      expect(result2.isAuto, isTrue);

      final result3 = CategoryGuesser.guess(title: 'wifi recharge', history: history);
      expect(result3.category, 'Personal');
      expect(result3.isAuto, isTrue);
    });

    test('multi-item consistent detection: chai and samosa -> both Food', () {
      final result = CategoryGuesser.guess(
        title: 'chai and samosa',
        history: history,
      );
      expect(result.category, 'Food');
      expect(result.isMixed, isFalse);
    });

    test('multi-item mixed detection: chai and textbook -> Food and College/Study', () {
      final result = CategoryGuesser.guess(
        title: 'chai and textbook',
        history: history,
      );
      expect(result.isMixed, isTrue);
      expect(result.hint, isNotNull);
    });

    test('unknown title produces null category or fallback', () {
      final result = CategoryGuesser.guess(
        title: 'xyz unknown item 123',
        history: history,
      );
      expect(result.category, isNull);
      expect(result.isAuto, isFalse);
    });
  });

  group('RecentItemsHelper Ranking Tests', () {
    final now = DateTime.now();
    final transactions = [
      ExpenseTransaction(
        id: 't-1',
        userId: 'u',
        title: 'Chai',
        category: 'Food',
        amount: 20.0,
        txType: 'spent',
        txDate: now.subtract(const Duration(days: 1)),
      ),
      ExpenseTransaction(
        id: 't-2',
        userId: 'u',
        title: 'Chai',
        category: 'Food',
        amount: 25.0,
        txType: 'spent',
        txDate: now.subtract(const Duration(days: 2)),
      ),
      ExpenseTransaction(
        id: 't-3',
        userId: 'u',
        title: 'Metro',
        category: 'Transport',
        amount: 40.0,
        txType: 'spent',
        txDate: now.subtract(const Duration(days: 1)),
      ),
      ExpenseTransaction(
        id: 't-4',
        userId: 'u',
        title: 'Printout',
        category: 'College/Study',
        amount: 15.0,
        txType: 'spent',
        txDate: now.subtract(const Duration(days: 10)),
      ),
      // 100 days old -> outside 90-day window
      ExpenseTransaction(
        id: 't-old',
        userId: 'u',
        title: 'Old Textbook',
        category: 'College/Study',
        amount: 500.0,
        txType: 'spent',
        txDate: now.subtract(const Duration(days: 100)),
      ),
    ];

    test('computeRecentItems returns top items within 90 days ranked by frequency and recency', () {
      final top = RecentItemsHelper.computeRecentItems(transactions, now);
      expect(top.length, 3);
      // Chai appeared twice recently, should be #1
      expect(top.first.title, 'Chai');
      expect(top.first.category, 'Food');
      expect(top.first.lastAmount, 20.0);
      expect(top.first.count, 2);
      // Old item excluded
      expect(top.any((t) => t.title == 'Old Textbook'), isFalse);
    });
  });

  group('SavingsGoal Model Tests', () {
    test('progress and isTargetReached calculations', () {
      final goal = SavingsGoal(
        id: 'g-1',
        userId: 'u',
        name: 'Sony WH-1000XM5',
        targetAmount: 25000.0,
        savedAmount: 15000.0,
        iconKey: 'headphones',
        isGeneral: false,
        isFeatured: true,
        status: 'active',
        sortOrder: 0,
        createdAt: DateTime.now(),
      );

      expect(goal.progress, closeTo(0.6, 0.001));
      expect(goal.isTargetReached, isFalse);

      final completedGoal = goal.copyWith(savedAmount: 26000.0);
      expect(completedGoal.progress, 1.0);
      expect(completedGoal.isTargetReached, isTrue);
    });
  });

  group('WalletDeck Widget & 4 Cards Responsive Tests', () {
    testWidgets('renders all 4 cards and dots for current active month', (tester) async {
      tester.view.physicalSize = const Size(800, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const settings = ExpenseSettings(
        userId: 'u',
        monthlyAllowance: 12000.0,
        totalSavings: 5000.0,
        lastResetMonth: '2026-11',
      );

      final goal = SavingsGoal(
        id: 'g-1',
        userId: 'u',
        name: 'Noise Cancelling Headphones',
        targetAmount: 20000.0,
        savedAmount: 8000.0,
        iconKey: 'headphones',
        isGeneral: false,
        isFeatured: true,
        status: 'active',
        sortOrder: 0,
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            expenseResetServiceProvider.overrideWithValue(FakeExpenseResetService()),
            expenseSettingsProvider.overrideWith(() => TestExpenseSettingsNotifier(settings)),
            allTransactionsProvider.overrideWith(() => TestAllTransactionsNotifier([])),
            savingsGoalsProvider.overrideWith(() => TestSavingsGoalsNotifier([goal])),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ExpensesScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Wallet Deck exists
      expect(find.byType(WalletDeck), findsOneWidget);

      // Card 1: This Month is at front
      expect(find.byType(ThisMonthCard), findsOneWidget);
      expect(find.text('This month'), findsOneWidget);

      // 5 dots indicator exists
      expect(find.byKey(const Key('wallet_deck_dot_0')), findsOneWidget);
      expect(find.byKey(const Key('wallet_deck_dot_1')), findsOneWidget);
      expect(find.byKey(const Key('wallet_deck_dot_2')), findsOneWidget);
      expect(find.byKey(const Key('wallet_deck_dot_3')), findsOneWidget);
      expect(find.byKey(const Key('wallet_deck_dot_4')), findsOneWidget);
    });

    testWidgets('deck dots change active card on dot tap', (tester) async {
      tester.view.physicalSize = const Size(800, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const settings = ExpenseSettings(
        userId: 'u',
        monthlyAllowance: 10000.0,
        totalSavings: 2000.0,
        lastResetMonth: '2026-11',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            expenseResetServiceProvider.overrideWithValue(FakeExpenseResetService()),
            expenseSettingsProvider.overrideWith(() => TestExpenseSettingsNotifier(settings)),
            allTransactionsProvider.overrideWith(() => TestAllTransactionsNotifier([])),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ExpensesScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap on dot 1 (Today)
      await tester.tap(find.byKey(const Key('wallet_deck_dot_1')));
      await tester.pumpAndSettle();
      expect(find.byType(TodayCard), findsOneWidget);

      // Tap on dot 2 (Credit)
      await tester.tap(find.byKey(const Key('wallet_deck_dot_2')));
      await tester.pumpAndSettle();
      expect(find.byType(CreditCard), findsOneWidget);

      // Tap on dot 3 (Categories)
      await tester.tap(find.byKey(const Key('wallet_deck_dot_3')));
      await tester.pumpAndSettle();
      expect(find.byType(CategoriesCard), findsOneWidget);

      // Tap on dot 4 (Goal)
      await tester.tap(find.byKey(const Key('wallet_deck_dot_4')));
      await tester.pumpAndSettle();
      expect(find.byType(GoalCard), findsOneWidget);
    });
  });
}
