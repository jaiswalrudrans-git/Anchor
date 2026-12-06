import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anchor/core/constants/theme.dart';
import 'package:anchor/core/services/expense_reset_service.dart';
import 'package:anchor/core/services/notification_scheduler.dart';
import 'package:anchor/core/utils/credit_math.dart';
import 'package:anchor/core/utils/date_utils.dart';
import 'package:anchor/core/utils/expense_utils.dart';
import 'package:anchor/models/credit_settings.dart';
import 'package:anchor/models/expense_month_summary.dart';
import 'package:anchor/models/expense_settings.dart';
import 'package:anchor/models/expense_transaction.dart';
import 'package:anchor/models/notification_settings.dart';
import 'package:anchor/models/savings_goal.dart';
import 'package:anchor/providers/expenses_providers.dart';
import 'package:anchor/screens/expenses/expenses_screen.dart';
import 'package:anchor/screens/expenses/widgets/add_transaction_sheet.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/categories_card.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/credit_card.dart';
import 'package:anchor/widgets/quick_add/quick_add_sheet.dart';

class _FakeReset extends ExpenseResetService {
  @override
  Future<void> runMonthlyReset() async {}
}

class _TestSettings extends ExpenseSettingsNotifier {
  ExpenseSettings? current;
  _TestSettings(this.current);
  @override
  Future<ExpenseSettings?> build() async => current;
  @override
  Future<void> refreshSettings() async => state = AsyncData(current);
}

class _TestCreditSettings extends CreditSettingsNotifier {
  CreditSettings? current;
  _TestCreditSettings(this.current);
  @override
  Future<CreditSettings?> build() async => current;
  @override
  Future<void> refresh() async => state = AsyncData(current);
}

class _TestTxs extends AllTransactionsNotifier {
  List<ExpenseTransaction> list;
  _TestTxs(this.list);
  @override
  Future<List<ExpenseTransaction>> build() async => list;
  @override
  Future<void> refresh() async => state = AsyncData(list);
}

class _TestSummaries extends MonthSummariesNotifier {
  final List<ExpenseMonthSummary> list;
  _TestSummaries(this.list);
  @override
  Future<List<ExpenseMonthSummary>> build() async => list;
  @override
  Future<void> refresh() async => state = AsyncData(list);
}

class _TestGoals extends SavingsGoalsNotifier {
  @override
  Future<List<SavingsGoal>> build() async => [];
  @override
  Future<void> refresh() async => state = const AsyncData([]);
}

Widget _wrapApp({
  required Widget home,
  ExpenseSettings? settings,
  CreditSettings? creditSettings,
  List<ExpenseTransaction> txs = const [],
  List<ExpenseMonthSummary> summaries = const [],
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) {
  return ProviderScope(
    overrides: [
      expenseResetServiceProvider.overrideWithValue(_FakeReset()),
      expenseSettingsProvider.overrideWith(() => _TestSettings(settings)),
      creditSettingsProvider.overrideWith(() => _TestCreditSettings(creditSettings)),
      allTransactionsProvider.overrideWith(() => _TestTxs(txs)),
      monthSummariesProvider.overrideWith(() => _TestSummaries(summaries)),
      savingsGoalsProvider.overrideWith(() => _TestGoals()),
    ],
    child: MaterialApp(
      theme: buildTheme(brightness, AppAccent.iris),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: home,
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Part C1 - Credit Math, Due Days & Utilization Pure Tests', () {
    test('multi-month carry-in, partial/full repayment, paid-ahead, and month boundary', () {
      final txs = [
        // Month 1 (2026-10): credit purchase on 31st -> 2000, paid 500 -> carriedIn to Nov = 1500
        ExpenseTransaction(
          id: 'c1',
          userId: 'u',
          title: 'Groceries',
          category: 'Food',
          amount: 2000,
          txType: 'spent',
          account: ExpenseAccount.credit,
          txDate: DateTime(2026, 10, 31, 22, 30),
        ),
        ExpenseTransaction(
          id: 'p1',
          userId: 'u',
          title: 'Part pay',
          category: 'General',
          amount: 500,
          txType: 'credit_payment',
          account: ExpenseAccount.credit,
          txDate: DateTime(2026, 10, 20),
        ),
        // Month 2 (2026-11): Nov 1 payment 1000, Nov 12 taken 1200 -> outstanding = 1500 + 1200 - 1000 = 1700
        ExpenseTransaction(
          id: 'p2',
          userId: 'u',
          title: 'Oct bill',
          category: 'General',
          amount: 1000,
          txType: 'credit_payment',
          account: ExpenseAccount.credit,
          txDate: DateTime(2026, 11, 1, 0, 5),
        ),
        ExpenseTransaction(
          id: 'c2',
          userId: 'u',
          title: 'Flight',
          category: 'Travel',
          amount: 1200,
          txType: 'spent',
          account: ExpenseAccount.credit,
          txDate: DateTime(2026, 11, 12),
        ),
        // Month 3 (2026-12): Dec 5 full pay 2000 -> outstanding = 1700 + 0 - 2000 = -300 (paid ahead!)
        ExpenseTransaction(
          id: 'p3',
          userId: 'u',
          title: 'Bill pay',
          category: 'General',
          amount: 2000,
          txType: 'credit_payment',
          account: ExpenseAccount.credit,
          txDate: DateTime(2026, 12, 5),
        ),
      ];

      final oct = CreditMath.computeMonthStats(txs, '2026-10');
      expect(oct.carriedIn, 0);
      expect(oct.creditTaken, 2000);
      expect(oct.creditRepaid, 500);
      expect(oct.outstanding, 1500);

      final nov = CreditMath.computeMonthStats(txs, '2026-11');
      expect(nov.carriedIn, 1500);
      expect(nov.creditTaken, 1200);
      expect(nov.creditRepaid, 1000);
      expect(nov.outstanding, 1700);
      expect(nov.isPaidAhead, isFalse);

      final dec = CreditMath.computeMonthStats(txs, '2026-12');
      expect(dec.carriedIn, 1700);
      expect(dec.creditTaken, 0);
      expect(dec.creditRepaid, 2000);
      expect(dec.outstanding, -300);
      expect(dec.isPaidAhead, isTrue);

      // Deleting c2 makes total outstanding = -300 - 1200 = -1500 -> paidAheadIfDeleted = 1500
      expect(CreditMath.paidAheadIfDeleted(txs, txs[3]), 1500);
    });

    test('dueDateForMonth clamps due day 31 across 28, 29, 30, 31 day months', () {
      expect(CreditMath.dueDateForMonth(2026, 2, 31), DateTime(2026, 2, 28));
      expect(CreditMath.dueDateForMonth(2024, 2, 31), DateTime(2024, 2, 29));
      expect(CreditMath.dueDateForMonth(2026, 4, 31), DateTime(2026, 4, 30));
      expect(CreditMath.dueDateForMonth(2026, 1, 31), DateTime(2026, 1, 31));
    });

    test('utilization tones hit exact thresholds 69/70/89/90/100%', () {
      expect(
        CreditMath.utilizationTone(6900, 10000),
        CreditUtilizationTone.accent,
      );
      expect(
        CreditMath.utilizationTone(7000, 10000),
        CreditUtilizationTone.caution,
      );
      expect(
        CreditMath.utilizationTone(8900, 10000),
        CreditUtilizationTone.caution,
      );
      expect(
        CreditMath.utilizationTone(9000, 10000),
        CreditUtilizationTone.danger,
      );
      expect(
        CreditMath.utilizationTone(10000, 10000),
        CreditUtilizationTone.danger,
      );
    });

    test('debit wallet outflow includes credit_payment and ignores credit purchases (with Debit parity)', () async {
      final now = DateTime.now();
      final debitOnlyContainer = ProviderContainer(
        overrides: [
          expenseSettingsProvider.overrideWith(
            () => _TestSettings(
              ExpenseSettings(
                userId: 'u',
                monthlyAllowance: 10000,
                lastResetMonth: AppDateUtils.monthKey(now),
              ),
            ),
          ),
          allTransactionsProvider.overrideWith(
            () => _TestTxs([
              ExpenseTransaction(
                id: 'd1',
                userId: 'u',
                title: 'Lunch',
                category: 'Food',
                amount: 1000,
                txType: 'spent',
                txDate: now,
              ),
            ]),
          ),
        ],
      );
      await debitOnlyContainer.read(expenseSettingsProvider.future);
      await debitOnlyContainer.read(allTransactionsProvider.future);
      expect(debitOnlyContainer.read(currentMonthSpentProvider), 1000);
      expect(debitOnlyContainer.read(currentMonthRemainingBalanceProvider), 9000);

      // Add 2500 credit purchase & 400 bill payment:
      // Outflow = 1000 + 400 = 1400 (2500 credit purchase does NOT affect Debit remaining)
      final withCreditContainer = ProviderContainer(
        overrides: [
          expenseSettingsProvider.overrideWith(
            () => _TestSettings(
              ExpenseSettings(
                userId: 'u',
                monthlyAllowance: 10000,
                lastResetMonth: AppDateUtils.monthKey(now),
              ),
            ),
          ),
          allTransactionsProvider.overrideWith(
            () => _TestTxs([
              ExpenseTransaction(
                id: 'd1',
                userId: 'u',
                title: 'Lunch',
                category: 'Food',
                amount: 1000,
                txType: 'spent',
                txDate: now,
              ),
              ExpenseTransaction(
                id: 'c1',
                userId: 'u',
                title: 'Shoes',
                category: 'Personal',
                amount: 2500,
                txType: 'spent',
                account: ExpenseAccount.credit,
                txDate: now,
              ),
              ExpenseTransaction(
                id: 'p1',
                userId: 'u',
                title: 'Credit paid',
                category: 'General',
                amount: 400,
                txType: 'credit_payment',
                account: ExpenseAccount.credit,
                txDate: now,
              ),
            ]),
          ),
        ],
      );
      await withCreditContainer.read(expenseSettingsProvider.future);
      await withCreditContainer.read(allTransactionsProvider.future);
      expect(withCreditContainer.read(currentMonthSpentProvider), 1400);
      expect(withCreditContainer.read(currentMonthRemainingBalanceProvider), 8600);
      expect(withCreditContainer.read(totalCreditOutstandingProvider), 2100);

      // Month close leftover uses debit outflow (1000 + 400 = 1400):
      final close = ExpenseResetService.computeMonthClose(
        allowance: 10000,
        received: 0,
        spent: 1400,
        saved: 0,
      );
      expect(close.remainder, 8600);
      expect(close.carriedToSavings, 8600);

      // Day net ignores credit purchases (-1000 - 400 = -1400) & reports 2500 creditTaken:
      final allTxs = withCreditContainer.read(allTransactionsProvider).value!;
      expect(calculateDayNetSpend(allTxs), -1400);
      expect(calculateDayCreditTaken(allTxs), 2500);
    });

    test('category breakdown includes debit + credit purchases, excludes credit_payment, respects filter', () async {
      final now = DateTime.now();
      final container = ProviderContainer(
        overrides: [
          allTransactionsProvider.overrideWith(
            () => _TestTxs([
              ExpenseTransaction(
                id: '1',
                userId: 'u',
                title: 'Dosa',
                category: 'Food',
                amount: 200,
                txType: 'spent',
                account: ExpenseAccount.debit,
                txDate: now,
              ),
              ExpenseTransaction(
                id: '2',
                userId: 'u',
                title: 'Pizza',
                category: 'Food',
                amount: 300,
                txType: 'spent',
                account: ExpenseAccount.credit,
                txDate: now,
              ),
              ExpenseTransaction(
                id: '3',
                userId: 'u',
                title: 'Bill',
                category: 'General',
                amount: 500,
                txType: 'credit_payment',
                account: ExpenseAccount.credit,
                txDate: now,
              ),
              ExpenseTransaction(
                id: '4',
                userId: 'u',
                title: 'Stipend',
                category: 'General',
                amount: 1000,
                txType: 'received',
                account: ExpenseAccount.debit,
                txDate: now,
              ),
            ]),
          ),
        ],
      );
      await container.read(allTransactionsProvider.future);

      // All -> 200 + 300 = 500 (bill & received excluded)
      expect(container.read(categorySpendBreakdownProvider).totalSpent, 500);
      expect(container.read(categorySpendBreakdownProvider).topCategory, 'Food');

      // Debit -> 200
      container.read(ledgerAccountFilterProvider.notifier).setFilter(LedgerAccountFilter.debit);
      expect(container.read(categorySpendBreakdownProvider).totalSpent, 200);

      // Credit -> 300 (purchase only)
      container.read(ledgerAccountFilterProvider.notifier).setFilter(LedgerAccountFilter.credit);
      expect(container.read(categorySpendBreakdownProvider).totalSpent, 300);
    });
  });

  group('Part C1 - Log Sheet, Quick Add & Persistence Tests', () {
    testWidgets('top Debit | Credit toggle persists last_account and renders Credit taken / Credit paid validations', (tester) async {
      tester.view.physicalSize = const Size(500, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final now = DateTime.now();
      final settings = ExpenseSettings(
        userId: 'u',
        monthlyAllowance: 1000,
        lastResetMonth: AppDateUtils.monthKey(now),
      );
      final txs = [
        ExpenseTransaction(
          id: 'c1',
          userId: 'u',
          title: 'Headphones',
          category: 'Personal',
          amount: 2700,
          txType: 'spent',
          account: ExpenseAccount.credit,
          txDate: now,
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          settings: settings,
          txs: txs,
          home: const Scaffold(body: SingleChildScrollView(child: AddTransactionSheet())),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Credit
      await tester.tap(find.byKey(const Key('account_segment_credit')));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LastAccountNotifier.prefKey), ExpenseAccount.credit);

      // Credit taken: amount 500 -> button reads "Log ₹500 on credit"
      await tester.enterText(find.byKey(const Key('transaction_amount_field')), '500');
      await tester.pumpAndSettle();
      expect(find.text('Log ₹500 on credit'), findsOneWidget);

      // Switch to Credit paid
      await tester.tap(find.byKey(const Key('tx_type_credit_paid')));
      await tester.pumpAndSettle();
      expect(find.text('You owe ₹2,700.00'), findsOneWidget);
      expect(find.byKey(const Key('pay_full_credit_chip')), findsOneWidget);

      // Tap Pay full -> fills 2,700 & triggers over-debit warning (allowance is 1,000)
      await tester.tap(find.byKey(const Key('pay_full_credit_chip')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('credit_paid_over_debit_warning')), findsOneWidget);
      final payBtn = tester.widget<ElevatedButton>(
        find.byKey(const Key('save_transaction_button')),
      );
      expect(payBtn.onPressed, isNotNull);

      // Overpay (> 2700) disables submit
      await tester.enterText(find.byKey(const Key('transaction_amount_field')), '3000');
      await tester.pumpAndSettle();
      final disabledBtn = tester.widget<ElevatedButton>(
        find.byKey(const Key('save_transaction_button')),
      );
      expect(disabledBtn.onPressed, isNull);
    });

    testWidgets('Credit paid disables when nothing to repay & QuickAdd Expense shows Debit|Credit', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _wrapApp(
          textScale: 1.3,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  key: const Key('open_qa_btn'),
                  onPressed: () =>
                      QuickAddSheet.show(ctx, initialType: QuickAddType.expense),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_qa_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('account_segment_credit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tx_type_credit_paid')));
      await tester.pumpAndSettle();

      expect(find.text('Nothing to repay'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('transaction_amount_field')), '100');
      await tester.pumpAndSettle();

      final doneBtn = tester.widget<ElevatedButton>(
        find.byKey(const Key('quick_add_done_button')),
      );
      expect(doneBtn.onPressed, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('Part C1 - CreditCard, Ledger, History, Responsive & Guard Tests', () {
    testWidgets('CreditCard shows taken, repaid, to repay, due chip, utilization and opens details/settings', (tester) async {
      tester.view.physicalSize = const Size(440, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final now = DateTime.now();
      final txs = [
        ExpenseTransaction(
          id: 'c1',
          userId: 'u',
          title: 'Laptop Charger',
          category: 'Personal',
          amount: 4200,
          txType: 'spent',
          account: ExpenseAccount.credit,
          txDate: now,
        ),
        ExpenseTransaction(
          id: 'p1',
          userId: 'u',
          title: 'Bill Payment',
          category: 'General',
          amount: 1500,
          txType: 'credit_payment',
          account: ExpenseAccount.credit,
          txDate: now,
        ),
      ];
      final creditSettings = CreditSettings(
        userId: 'u',
        creditLimit: 20000,
        billDueDay: now.day, // Due today
        updatedAt: now,
      );

      await tester.pumpWidget(
        _wrapApp(
          txs: txs,
          creditSettings: creditSettings,
          home: const Scaffold(
            body: Center(
              child: SizedBox(width: 400, height: 240, child: CreditCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Credit'), findsOneWidget);
      expect(find.text('Due today'), findsOneWidget);
      expect(find.text('₹2.7k'), findsOneWidget);
      expect(find.text('Credit taken'), findsOneWidget);
      expect(find.text('Pay bill'), findsOneWidget);
      expect(find.byKey(const Key('credit_utilization_bar')), findsOneWidget);

      // Tap card body -> opens CreditDetailsSheet
      await tester.tap(find.text('₹2.7k'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('credit_details_sheet')), findsOneWidget);
      expect(find.text('LAST 6 MONTHS'), findsOneWidget);

      // Tap Edit credit settings
      await tester.tap(find.byKey(const Key('edit_credit_settings_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('credit_settings_sheet')), findsOneWidget);
    });

    testWidgets('Ledger displays Credit badges, day suffix, filter chips and History shows credit rows', (tester) async {
      tester.view.physicalSize = const Size(500, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final now = DateTime.now();
      final prevMonth = AppDateUtils.prevMonthKey(AppDateUtils.monthKey(now));
      final pastSummary = ExpenseMonthSummary(
        id: 's1',
        userId: 'u',
        month: prevMonth,
        allowance: 10000,
        received: 0,
        spent: 3000,
        saved: 0,
        remainder: 7000,
        carriedToSavings: 7000,
        creditTaken: 1800,
        creditRepaid: 1000,
        creditOwedEnd: 800,
        closedAt: now,
      );

      final txs = [
        ExpenseTransaction(
          id: 'd1',
          userId: 'u',
          title: 'Tea',
          category: 'Food',
          amount: 50,
          txType: 'spent',
          account: ExpenseAccount.debit,
          txDate: now,
        ),
        ExpenseTransaction(
          id: 'c1',
          userId: 'u',
          title: 'Dinner',
          category: 'Food',
          amount: 800,
          txType: 'spent',
          account: ExpenseAccount.credit,
          txDate: now,
        ),
        ExpenseTransaction(
          id: 'p1',
          userId: 'u',
          title: 'Nov statement',
          category: 'General',
          amount: 500,
          txType: 'credit_payment',
          account: ExpenseAccount.credit,
          txDate: now,
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          txs: txs,
          summaries: [pastSummary],
          settings: ExpenseSettings(
            userId: 'u',
            monthlyAllowance: 10000,
            lastResetMonth: AppDateUtils.monthKey(now),
          ),
          home: const ExpensesScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Ledger badges & suffixes
      expect(find.text('Food · Credit'), findsOneWidget);
      expect(find.text('on credit'), findsOneWidget);
      expect(find.text('Bill'), findsOneWidget);
      expect(find.textContaining('on credit', findRichText: true), findsWidgets);

      // Filter by Credit -> Tea (debit) disappears, Dinner & Nov statement remain
      await tester.tap(find.byKey(const Key('ledger_account_filter_credit')));
      await tester.pumpAndSettle();
      expect(find.text('Tea'), findsNothing);
      expect(find.text('Dinner'), findsOneWidget);
      expect(find.text('Nov statement'), findsOneWidget);

      // Check Categories card shows Credit scope badge
      await tester.tap(find.byKey(const Key('wallet_deck_dot_3')));
      await tester.pumpAndSettle();
      expect(find.byType(CategoriesCard), findsOneWidget);
      expect(find.text('Credit'), findsWidgets);

      // Check History tab shows Credit taken / Credit paid / Still owed at month end
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      final historyCard = find.byKey(ValueKey('history_month_card_$prevMonth'));
      expect(
        find.descendant(of: historyCard, matching: find.text('Credit taken')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: historyCard, matching: find.text('Credit paid')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: historyCard,
          matching: find.text('Still owed at month end'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Expenses screen with CreditCard has zero overflow across compact/tablet/desktop at textScale 1.3', (tester) async {
      final sizes = [
        const Size(320, 568),
        const Size(360, 640),
        const Size(412, 915),
        const Size(800, 1280),
        const Size(1280, 800),
      ];

      final now = DateTime.now();
      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          _wrapApp(
            textScale: 1.3,
            settings: ExpenseSettings(
              userId: 'u',
              monthlyAllowance: 10000,
              lastResetMonth: AppDateUtils.monthKey(now),
            ),
            creditSettings: CreditSettings(
              userId: 'u',
              creditLimit: 20000,
              billDueDay: now.day,
              updatedAt: now,
            ),
            txs: [
              ExpenseTransaction(
                id: 'c1',
                userId: 'u',
                title: 'Order',
                category: 'Food',
                amount: 1200,
                txType: 'spent',
                account: ExpenseAccount.credit,
                txDate: now,
              ),
            ],
            home: const ExpensesScreen(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('wallet_deck_dot_2')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
      }
      addTearDown(tester.view.resetPhysicalSize);
    });

    test('dataCredit color contrast >= 3:1 vs card faces across all 7 accents in light & dark', () {
      for (final accent in AppAccent.values) {
        final light = AppPalette.light(accent);
        final lightFace = Color.alphaBlend(
          light.dataCredit.withValues(alpha: 0.10),
          light.cardRaised,
        );
        expect(
          ContrastHelper.contrastRatio(light.dataCredit, lightFace),
          greaterThanOrEqualTo(3.0),
          reason: 'Light dataCredit failed 3:1 for ${accent.name}',
        );

        final dark = AppPalette.dark(accent);
        final darkFace = Color.alphaBlend(
          dark.dataCredit.withValues(alpha: 0.14),
          dark.cardRaised,
        );
        expect(
          ContrastHelper.contrastRatio(dark.dataCredit, darkFace),
          greaterThanOrEqualTo(3.0),
          reason: 'Dark dataCredit failed 3:1 for ${accent.name}',
        );
      }
    });

    test('NotificationScheduler schedules credit bill reminders 2 days before & due day and skips when 0', () {
      const settingsEnabled = NotificationSettings(
        creditBillReminderEnabled: true,
        eveningTime: '20:00',
      );
      final now = DateTime(2026, 12, 10, 10, 0);

      final reminders = NotificationScheduler.calculateCreditBillReminders(
        settings: settingsEnabled,
        billDueDay: 15,
        outstanding: 2700,
        now: now,
      );
      expect(reminders.length, 2);
      expect(reminders[0].scheduledDate, DateTime(2026, 12, 13, 20, 0));
      expect(reminders[1].scheduledDate, DateTime(2026, 12, 15, 20, 0));

      final zeroReminders = NotificationScheduler.calculateCreditBillReminders(
        settings: settingsEnabled,
        billDueDay: 15,
        outstanding: 0,
        now: now,
      );
      expect(zeroReminders, isEmpty);
    });

    test('Migration 008 SQL exists, targets expense_transactions & credit_settings with RLS', () {
      final sql = File('supabase/migrations/008_credit_account.sql').readAsStringSync();
      expect(sql, contains('public.expense_transactions'));
      expect(sql, contains("add column if not exists account text not null default 'debit'"));
      expect(sql, contains("'credit_payment'"));
      expect(sql, contains('create table if not exists public.credit_settings'));
      expect(sql, contains('alter table public.credit_settings enable row level security'));
      expect(sql, contains('public.expense_month_summaries'));
    });
  });
}
