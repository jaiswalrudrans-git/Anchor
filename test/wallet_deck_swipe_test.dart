import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anchor/core/constants/theme.dart';
import 'package:anchor/core/services/expense_reset_service.dart';
import 'package:anchor/core/utils/date_utils.dart';
import 'package:anchor/models/expense_month_summary.dart';
import 'package:anchor/models/expense_settings.dart';
import 'package:anchor/models/expense_transaction.dart';
import 'package:anchor/models/savings_goal.dart';
import 'package:anchor/providers/expenses_providers.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/categories_card.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/credit_card.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/this_month_card.dart';
import 'package:anchor/screens/expenses/widgets/deck_cards/today_card.dart';
import 'package:anchor/screens/expenses/widgets/wallet_deck.dart';
import 'package:anchor/screens/expenses/widgets/wallet_deck_physics.dart';

class _FakeResetService extends ExpenseResetService {
  @override
  Future<void> runMonthlyReset() async {}
}

class _TestSettings extends ExpenseSettingsNotifier {
  final ExpenseSettings? s;
  _TestSettings(this.s);
  @override
  Future<ExpenseSettings?> build() async => s;
}

class _TestTxs extends AllTransactionsNotifier {
  final List<ExpenseTransaction> list;
  _TestTxs(this.list);
  @override
  Future<List<ExpenseTransaction>> build() async => list;
}

class _TestSummaries extends MonthSummariesNotifier {
  final List<ExpenseMonthSummary> list;
  _TestSummaries(this.list);
  @override
  Future<List<ExpenseMonthSummary>> build() async => list;
}

class _TestGoals extends SavingsGoalsNotifier {
  @override
  Future<List<SavingsGoal>> build() async => [];
}

class _CustomMonthKey extends SelectedMonthKeyNotifier {
  final String monthKey;
  _CustomMonthKey(this.monthKey);
  @override
  String build() => monthKey;
}

Widget _buildDeckHarness({
  required Brightness brightness,
  String? selectedMonthKey,
}) {
  final now = DateTime.now();
  final currentMonth = AppDateUtils.monthKey(now);
  final monthToUse = selectedMonthKey ?? currentMonth;

  return ProviderScope(
    overrides: [
      expenseResetServiceProvider.overrideWithValue(_FakeResetService()),
      expenseSettingsProvider.overrideWith(
        () => _TestSettings(
          ExpenseSettings(
            userId: 'u',
            monthlyAllowance: 10000.0,
            lastResetMonth: currentMonth,
          ),
        ),
      ),
      allTransactionsProvider.overrideWith(
        () => _TestTxs([
          ExpenseTransaction(
            id: 'tx-1',
            userId: 'u',
            title: 'Lunch',
            category: 'Food',
            amount: 250,
            txType: 'spent',
            txDate: now,
          ),
        ]),
      ),
      monthSummariesProvider.overrideWith(() => _TestSummaries([])),
      savingsGoalsProvider.overrideWith(() => _TestGoals()),
      selectedMonthKeyProvider.overrideWith(() => _CustomMonthKey(monthToUse)),
    ],
    child: MaterialApp(
      theme: buildTheme(brightness, AppAccent.iris),
      home: const Scaffold(
        body: Padding(
          padding: EdgeInsets.all(16.0),
          child: WalletDeck(),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'motion_mode': 'full'});
  });

  group('Part B2 - WalletDeckPhysics Straight-Line Pure Tests', () {
    const order5 = [0, 1, 2, 3, 4];
    const deckWidth = 400.0;
    const tMax = 0.55 * deckWidth; // 220.0

    test('phase 1 & phase 2 transforms at p = 0, 0.1, 0.25, 0.5, 0.75, 1.0 are straight linear mirrors', () {
      for (final p in [0.0, 0.1, 0.25, 0.5, 0.75, 1.0]) {
        final neg = WalletDeckPhysics.computeForwardTransition(
          order: order5,
          p: p,
          sign: -1,
          deckWidth: deckWidth,
        );
        final pos = WalletDeckPhysics.computeForwardTransition(
          order: order5,
          p: p,
          sign: 1,
          deckWidth: deckWidth,
        );

        expect(neg.length, 5);
        expect(pos.length, 5);

        for (int i = 0; i < neg.length; i++) {
          expect(neg[i].cardIndex, pos[i].cardIndex);
          // Rotation is ALWAYS 0
          expect(neg[i].rotation, 0.0);
          expect(pos[i].rotation, 0.0);
          // Mirrors only on X
          expect(neg[i].dx, closeTo(-pos[i].dx, 1e-6));
          // Y and scale identical for both directions
          expect(neg[i].dy, closeTo(pos[i].dy, 1e-6));
          expect(neg[i].scale, closeTo(pos[i].scale, 1e-6));
        }

        final movingPos = p == 0.0
            ? pos.last
            : (p < 0.5 ? pos.last : pos.first);

        if (p < 0.5 && p > 0.0) {
          // Phase 1: y = 0, scale = 1, x strictly linear in p
          expect(movingPos.dy, 0.0);
          expect(movingPos.scale, 1.0);
          expect(movingPos.dx, closeTo(tMax * (p / 0.5), 1e-6));
          // Linear progression check: not sine!
          expect(movingPos.dx, isNot(closeTo(tMax * 0.70710678 * (p == 0.25 ? 1 : 0), 1.0)));
        } else if (p == 0.5) {
          // At p == 0.5: paint order already swapped (moving card under = first)
          expect(pos.first.cardIndex, 0);
          expect(pos.first.dx, closeTo(tMax, 1e-6));
        } else if (p == 0.75) {
          // Phase 2 at 0.75: x linearly halfway back (0.5 * T), y & scale linearly halfway to slot N-1 (14.0, 0.95)
          expect(pos.first.dx, closeTo(0.5 * tMax, 1e-6));
          expect(pos.first.dy, closeTo(14.0, 1e-6));
          expect(pos.first.scale, closeTo(0.95, 1e-6));
        } else if (p == 1.0) {
          expect(pos.first.dx, closeTo(0.0, 1e-6));
          expect(pos.first.dy, closeTo(28.0, 1e-6));
          expect(pos.first.scale, closeTo(0.90, 1e-6));
        }
      }
    });

    test('paint order flips cleanly at p = 0.5 and works for N = 5, 3, 2, 1', () {
      final beforeSwap = WalletDeckPhysics.computeForwardTransition(
        order: [0, 1, 2, 3, 4],
        p: 0.49,
        sign: -1,
        deckWidth: 400,
      );
      final atSwap = WalletDeckPhysics.computeForwardTransition(
        order: [0, 1, 2, 3, 4],
        p: 0.50,
        sign: -1,
        deckWidth: 400,
      );
      expect(beforeSwap.last.cardIndex, 0); // on top
      expect(atSwap.first.cardIndex, 0); // under

      // N = 2
      final twoCards = WalletDeckPhysics.computeForwardTransition(
        order: [0, 1],
        p: 1.0,
        sign: 1,
        deckWidth: 400,
      );
      expect(twoCards.first.cardIndex, 0);
      expect(twoCards.first.dy, 14.0);
      expect(twoCards.first.scale, 0.95);
      expect(twoCards.last.cardIndex, 1);
      expect(twoCards.last.dy, 0.0);
      expect(twoCards.last.scale, 1.0);

      // N = 3 (past months)
      final threeCards = WalletDeckPhysics.computeForwardTransition(
        order: [0, 1, 2],
        p: 0.75,
        sign: -1,
        deckWidth: 400,
      );
      expect(threeCards.length, 3);
      expect(threeCards.first.cardIndex, 0);
      expect(threeCards.last.cardIndex, 1);

      // N = 1
      final oneCard = WalletDeckPhysics.computeForwardTransition(
        order: [0],
        p: 0.5,
        sign: -1,
        deckWidth: 400,
      );
      expect(oneCard.length, 1);
      expect(oneCard.first.dx, 0.0);
    });

    test('backward transition is exact reverse of forward', () {
      const order = [1, 2, 3, 4, 0];
      final bwd = WalletDeckPhysics.computeBackwardTransition(
        order: order,
        progress: 0.25,
        sign: -1,
        deckWidth: 400,
      );
      final fwd = WalletDeckPhysics.computeForwardTransition(
        order: [0, 1, 2, 3, 4],
        p: 0.75,
        sign: -1,
        deckWidth: 400,
      );
      for (int i = 0; i < bwd.length; i++) {
        expect(bwd[i].cardIndex, fwd[i].cardIndex);
        expect(bwd[i].dx, closeTo(fwd[i].dx, 1e-6));
        expect(bwd[i].dy, closeTo(fwd[i].dy, 1e-6));
        expect(bwd[i].scale, closeTo(fwd[i].scale, 1e-6));
        expect(bwd[i].rotation, 0.0);
      }
    });

    test('drag progress and commit logic handle both positive and negative values identically', () {
      expect(
        WalletDeckPhysics.computeDragProgress(-110, 400),
        closeTo(WalletDeckPhysics.computeDragProgress(110, 400), 1e-6),
      );
      expect(
        WalletDeckPhysics.shouldCommitDrag(dx: -70, velocityX: 0, deckWidth: 400),
        isTrue,
      );
      expect(
        WalletDeckPhysics.shouldCommitDrag(dx: 70, velocityX: 0, deckWidth: 400),
        isTrue,
      );
      expect(
        WalletDeckPhysics.shouldCommitDrag(dx: -5, velocityX: -650, deckWidth: 400),
        isTrue,
      );
      expect(
        WalletDeckPhysics.shouldCommitDrag(dx: 5, velocityX: 650, deckWidth: 400),
        isTrue,
      );
      expect(
        WalletDeckPhysics.shouldCommitDrag(dx: -20, velocityX: -100, deckWidth: 400),
        isFalse,
      );
    });
  });

  group('Part B2 - WalletDeck Two-Way Gesture, Input & Wrap Tests', () {
    testWidgets('touch drag right-to-left and left-to-right BOTH advance to next card', (tester) async {
      tester.view.physicalSize = const Size(500, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_buildDeckHarness(brightness: Brightness.dark));
      await tester.pumpAndSettle();

      // Starts on Card 0 (ThisMonthCard)
      expect(find.byType(ThisMonthCard), findsOneWidget);
      final deckCenter = tester.getCenter(find.byType(ThisMonthCard).last);

      // 1. Swipe right-to-left -> Card 1 (TodayCard)
      await tester.dragFrom(deckCenter, const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(find.text('Daily safe spend'), findsNothing);
      expect(find.byType(TodayCard), findsOneWidget);

      // 2. Swipe left-to-right -> Card 2 (CreditCard) (STILL next card in sequence!)
      await tester.dragFrom(deckCenter, const Offset(160, 0));
      await tester.pumpAndSettle();
      expect(find.byType(CreditCard), findsOneWidget);
    });

    testWidgets('mouse drag both ways, fling both ways, and short drag cancel work cleanly', (tester) async {
      tester.view.physicalSize = const Size(500, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_buildDeckHarness(brightness: Brightness.light));
      await tester.pumpAndSettle();

      final deckCenter = tester.getCenter(find.byType(WalletDeck));

      // Mouse drag right (+150) -> advances to Card 1 (Today)
      await tester.dragFrom(
        tester.getCenter(find.byType(ThisMonthCard).last),
        const Offset(150, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();

      // Verify Semantics active card is 2 of 5 (Today)
      final container = ProviderScope.containerOf(tester.element(find.byType(WalletDeck)));
      expect(container.read(walletDeckIndexProvider), 1);

      // Short drag cancels back to Card 1
      await tester.dragFrom(deckCenter, const Offset(-20, 0));
      await tester.pumpAndSettle();
      expect(container.read(walletDeckIndexProvider), 1);

      // Fling left (negative velocity) -> advances to Card 2 (Credit)
      await tester.flingFrom(deckCenter, const Offset(-90, 0), 1200);
      await tester.pumpAndSettle();
      expect(container.read(walletDeckIndexProvider), 2);

      // Fling right (positive velocity) -> advances to Card 3 (Categories)
      await tester.flingFrom(deckCenter, const Offset(90, 0), 1200);
      await tester.pumpAndSettle();
      expect(container.read(walletDeckIndexProvider), 3);
    });

    testWidgets('chevrons and keyboard arrows play forward/reverse including wrap from 0 to 4', (tester) async {
      tester.view.physicalSize = const Size(1000, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_buildDeckHarness(brightness: Brightness.dark));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(tester.element(find.byType(WalletDeck)));
      expect(container.read(walletDeckIndexProvider), 0);

      // Left chevron wraps card 0 -> card 4 (Goal)
      await tester.tap(find.byKey(const Key('wallet_deck_prev_button')));
      await tester.pump(const Duration(milliseconds: 100));
      // Mid-transition: still animating
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
      expect(container.read(walletDeckIndexProvider), 4);

      // Right chevron wraps card 4 -> card 0
      await tester.tap(find.byKey(const Key('wallet_deck_next_button')));
      await tester.pumpAndSettle();
      expect(container.read(walletDeckIndexProvider), 0);

      // Focus deck & ArrowRight / ArrowLeft
      final deckDetector = tester.widget<FocusableActionDetector>(
        find.descendant(
          of: find.byType(WalletDeck),
          matching: find.byType(FocusableActionDetector),
        ).first,
      );
      deckDetector.focusNode!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(container.read(walletDeckIndexProvider), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(container.read(walletDeckIndexProvider), 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('past month adapts to 3 cards (ThisMonth, Credit, Categories)', (tester) async {
      tester.view.physicalSize = const Size(500, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final prevMonth = AppDateUtils.prevMonthKey(AppDateUtils.monthKey(DateTime.now()));
      await tester.pumpWidget(
        _buildDeckHarness(
          brightness: Brightness.light,
          selectedMonthKey: prevMonth,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('wallet_deck_dot_0')), findsOneWidget);
      expect(find.byKey(const Key('wallet_deck_dot_1')), findsOneWidget);
      expect(find.byKey(const Key('wallet_deck_dot_2')), findsOneWidget);
      expect(find.byKey(const Key('wallet_deck_dot_3')), findsNothing);
      expect(find.byType(CategoriesCard), findsOneWidget);
      expect(find.byType(CreditCard), findsOneWidget);
      expect(find.byType(TodayCard), findsNothing);
    });
  });

  group('Part B2 - Mid-Swipe Straight-Line Golden Snapshots', () {
    for (final mode in [Brightness.light, Brightness.dark]) {
      for (final sign in [-1, 1]) {
        for (final p in [0.25, 0.75]) {
          testWidgets(
            'golden ${mode.name} dir_${sign == -1 ? 'left' : 'right'}_p_${(p * 100).round()}',
            (tester) async {
              tester.view.physicalSize = const Size(440, 320);
              tester.view.devicePixelRatio = 1.0;
              addTearDown(tester.view.resetPhysicalSize);

              await tester.pumpWidget(
                ProviderScope(
                  overrides: [
                    expenseResetServiceProvider.overrideWithValue(_FakeResetService()),
                    expenseSettingsProvider.overrideWith(
                      () => _TestSettings(
                        const ExpenseSettings(
                          userId: 'u',
                          monthlyAllowance: 10000.0,
                          lastResetMonth: '2026-12',
                        ),
                      ),
                    ),
                    allTransactionsProvider.overrideWith(() => _TestTxs([])),
                    monthSummariesProvider.overrideWith(() => _TestSummaries([])),
                    savingsGoalsProvider.overrideWith(() => _TestGoals()),
                  ],
                  child: MaterialApp(
                    theme: buildTheme(mode, AppAccent.iris),
                    home: Scaffold(
                      body: Center(
                        child: _MidSwipePreview(
                          p: p,
                          sign: sign,
                        ),
                      ),
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              await expectLater(
                find.byType(_MidSwipePreview),
                matchesGoldenFile(
                  'goldens/deck_swipe_${mode.name}_${sign == -1 ? 'left' : 'right'}_${(p * 100).round()}.png',
                ),
              );
            },
          );
        }
      }
    }
  });
}

class _MidSwipePreview extends ConsumerWidget {
  final double p;
  final int sign;

  const _MidSwipePreview({required this.p, required this.sign});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    const deckWidth = 400.0;
    const cardHeight = 240.0;
    final transforms = WalletDeckPhysics.computeForwardTransition(
      order: const [0, 1, 2, 3, 4],
      p: p,
      sign: sign,
      deckWidth: deckWidth,
    );

    return SizedBox(
      width: deckWidth,
      height: cardHeight + 28.0,
      child: ClipRect(
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final t in transforms)
              Positioned(
                top: 0,
                left: 0,
                width: deckWidth,
                height: cardHeight,
                child: Transform.translate(
                  offset: Offset(t.dx, t.dy),
                  child: Transform.scale(
                    scale: t.scale,
                    alignment: Alignment.topCenter,
                    child: Stack(
                      children: [
                        switch (t.cardIndex) {
                          0 => ThisMonthCard(parallaxDx: t.parallaxDx),
                          1 => TodayCard(parallaxDx: t.parallaxDx),
                          2 => CreditCard(parallaxDx: t.parallaxDx),
                          _ => CategoriesCard(parallaxDx: t.parallaxDx),
                        },
                        if (t.scrimAlpha > 0.01)
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24.0),
                              child: Container(
                                color: palette.background.withValues(
                                  alpha: t.scrimAlpha,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
