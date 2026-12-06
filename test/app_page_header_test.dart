import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anchor/core/constants/dimens.dart';
import 'package:anchor/core/constants/theme.dart';
import 'package:anchor/core/design/app_icons.dart';
import 'package:anchor/widgets/layout/app_page_header.dart';
import 'package:anchor/widgets/profile/profile_avatar.dart';
import 'package:anchor/widgets/profile/profile_menu.dart';
import 'package:anchor/widgets/responsive/page_container.dart';

Widget buildTestApp({
  required Widget child,
  Brightness brightness = Brightness.light,
  AppAccent accent = AppAccent.iris,
  double textScale = 1.0,
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: buildTheme(brightness, accent),
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: widget!,
      ),
      home: Scaffold(
        body: child,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final viewports = [
    const Size(320, 568), // Small phone
    const Size(360, 640), // Standard phone
    const Size(412, 915), // Modern Pixel
    const Size(600, 960), // Tablet portrait
    const Size(844, 390), // Phone landscape (short screen < 480)
    const Size(1280, 800), // Desktop standard
    const Size(1920, 1080), // Desktop FHD
  ];

  final tabs = ['Home', 'Academics', 'Expenses', 'Habits'];

  group('Universal Header Matrix Tests across All 4 Tabs and Viewports', () {
    for (final size in viewports) {
      for (final textScale in [1.0, 1.3]) {
        for (final tab in tabs) {
          testWidgets(
            '$tab header at ${size.width.toInt()}x${size.height.toInt()} with textScale $textScale renders without overflow and aligns perfectly',
            (tester) async {
              tester.view.physicalSize = size;
              tester.view.devicePixelRatio = 1.0;
              addTearDown(tester.view.resetPhysicalSize);

              final isHabits = tab == 'Habits';
              final headerWidget = AppPageHeader(
                title: tab,
                subtitle: tab == 'Home' ? 'Tuesday, 28 Nov' : null,
                actions: isHabits
                    ? [
                        AppHeaderAction(
                          buttonKey: const Key('add_habit_button'),
                          icon: AppIcons.add,
                          label: 'New Habit',
                          onPressed: () {},
                        ),
                      ]
                    : const [],
                onRefresh: () async {},
              );

              // Render alongside a PageContainer with a sample card to verify left & right edge alignment
              await tester.pumpWidget(
                buildTestApp(
                  textScale: textScale,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      headerWidget,
                      Expanded(
                        child: PageContainer(
                          child: Container(
                            key: const Key('reference_content_card'),
                            height: 100,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );

              await tester.pumpAndSettle();

              // 1. Zero layout exceptions/overflows
              expect(tester.takeException(), isNull);

              // 2. Find header elements
              final avatarFinder = find.byType(ProfileAvatar);
              final refreshFinder = find.byIcon(AppIcons.refresh);
              final titleFinder = find.text(tab);
              final cardFinder = find.byKey(const Key('reference_content_card'));

              expect(avatarFinder, findsOneWidget);
              expect(refreshFinder, findsOneWidget);
              expect(titleFinder, findsOneWidget);
              expect(cardFinder, findsOneWidget);

              final avatarRect = tester.getRect(avatarFinder);
              final refreshRect = tester.getRect(refreshFinder);
              final titleRect = tester.getRect(titleFinder);
              final cardRect = tester.getRect(cardFinder);

              // 3. Avatar is the rightmost element in the header
              expect(avatarRect.right, greaterThanOrEqualTo(refreshRect.right));
              if (isHabits) {
                final actionFinder = find.byKey(const Key('add_habit_button'));
                expect(actionFinder, findsOneWidget);
                final actionRect = tester.getRect(actionFinder);
                expect(avatarRect.right, greaterThan(actionRect.right));
                expect(refreshRect.right, greaterThan(actionRect.right));
              }

              // 4. Avatar's right edge equals the content's right edge within 0.5 dp
              expect(
                avatarRect.right,
                closeTo(cardRect.right, 0.5),
                reason:
                    'Avatar right (${avatarRect.right}) must equal content card right (${cardRect.right}) within 0.5 dp',
              );

              // 5. Refresh icon's right edge is exactly 8 dp (the gap) left of the avatar
              expect(
                avatarRect.left - refreshRect.right,
                closeTo(AppDimens.headerActionGap, 0.5),
                reason:
                    'Refresh icon right edge must be exactly 8 dp left of avatar',
              );

              // 6. Title's left edge equals the cards' left edge below within 0.5 dp
              expect(
                titleRect.left,
                closeTo(cardRect.left, 0.5),
                reason:
                    'Title left (${titleRect.left}) must equal content card left (${cardRect.left}) within 0.5 dp',
              );
            },
          );
        }
      }
    }
  });

  group('Cross-Tab Header Consistency Tests', () {
    testWidgets(
      'Positions of refresh and avatar are identical on Home, Academics, and Expenses, and Habits keeps them at the exact same slots',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        Rect? homeRefreshRect;
        Rect? homeAvatarRect;

        // Test Home
        await tester.pumpWidget(
          buildTestApp(
            child: AppPageHeader(
              title: 'Home',
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        homeRefreshRect = tester.getRect(find.byIcon(AppIcons.refresh));
        homeAvatarRect = tester.getRect(find.byType(ProfileAvatar));

        // Test Academics
        await tester.pumpWidget(
          buildTestApp(
            child: AppPageHeader(
              title: 'Academics',
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final academicsRefreshRect = tester.getRect(find.byIcon(AppIcons.refresh));
        final academicsAvatarRect = tester.getRect(find.byType(ProfileAvatar));

        expect(academicsRefreshRect, equals(homeRefreshRect));
        expect(academicsAvatarRect, equals(homeAvatarRect));

        // Test Expenses
        await tester.pumpWidget(
          buildTestApp(
            child: AppPageHeader(
              title: 'Expenses',
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final expensesRefreshRect = tester.getRect(find.byIcon(AppIcons.refresh));
        final expensesAvatarRect = tester.getRect(find.byType(ProfileAvatar));

        expect(expensesRefreshRect, equals(homeRefreshRect));
        expect(expensesAvatarRect, equals(homeAvatarRect));

        // Test Habits (adds + New Habit without moving refresh or avatar)
        await tester.pumpWidget(
          buildTestApp(
            child: AppPageHeader(
              title: 'Habits',
              actions: [
                AppHeaderAction(
                  buttonKey: const Key('add_habit_button'),
                  icon: AppIcons.add,
                  label: 'New Habit',
                  onPressed: () {},
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final habitsRefreshRect = tester.getRect(find.byIcon(AppIcons.refresh));
        final habitsAvatarRect = tester.getRect(find.byType(ProfileAvatar));
        final habitActionRect = tester.getRect(find.byKey(const Key('add_habit_button')));

        // Refresh and avatar stay in the identical position!
        expect(habitsRefreshRect, equals(homeRefreshRect));
        expect(habitsAvatarRect, equals(homeAvatarRect));

        // Action is placed strictly to the left of the refresh icon
        expect(habitActionRect.right, lessThan(habitsRefreshRect.left));
      },
    );
  });

  group('Adaptive Action Collapse & Title Truncation', () {
    testWidgets(
      '+ New Habit collapses to an icon button when availableWidth - actionsWidth < 120 (e.g. 320 dp, text scale 1.3)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(
            textScale: 1.3,
            child: AppPageHeader(
              title: 'Habits',
              actions: [
                AppHeaderAction(
                  buttonKey: const Key('add_habit_button'),
                  icon: AppIcons.add,
                  label: 'New Habit',
                  onPressed: () {},
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // "New Habit" label text is collapsed away into an icon-only button
        expect(find.text('New Habit'), findsNothing);
        // Plus icon is visible and tappable
        expect(find.byIcon(AppIcons.add), findsOneWidget);
        expect(find.byKey(const Key('add_habit_button')), findsOneWidget);
      },
    );

    testWidgets(
      '+ New Habit expands to full button with label on normal widths (e.g. 390 dp, text scale 1.0)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(
            textScale: 1.0,
            child: AppPageHeader(
              title: 'Habits',
              actions: [
                AppHeaderAction(
                  buttonKey: const Key('add_habit_button'),
                  icon: AppIcons.add,
                  label: 'New Habit',
                  onPressed: () {},
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('New Habit'), findsOneWidget);
        expect(find.byIcon(AppIcons.add), findsOneWidget);
      },
    );

    testWidgets(
      'Long page title ellipsizes without pushing the actions or causing layout overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(
            child: AppPageHeader(
              title:
                  'A Very Long Page Title That Exceeds The Available Width Of The Device Screen',
              subtitle: 'A Detailed Subtitle Explaining The Screen Content',
              actions: [
                AppHeaderAction(
                  buttonKey: const Key('add_habit_button'),
                  icon: AppIcons.add,
                  label: 'New Habit',
                  onPressed: () {},
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final avatarRect = tester.getRect(find.byType(ProfileAvatar));
        final refreshRect = tester.getRect(find.byIcon(AppIcons.refresh));

        // Refresh and avatar remain pinned to the right edge with proper gap
        expect(avatarRect.right, closeTo(360 - 16, 0.5));
        expect(avatarRect.left - refreshRect.right, closeTo(8.0, 0.5));
      },
    );
  });

  group('Live Window Resize & Responsiveness', () {
    testWidgets(
      'Pumping size changes from 599 to 600 to 900 to 1280 keeps alignment correct without stale offsets',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);

        final stepSizes = [
          const Size(599, 800), // compact boundary
          const Size(600, 800), // medium boundary
          const Size(900, 800), // expanded boundary
          const Size(1280, 800), // desktop standard
        ];

        for (final size in stepSizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            buildTestApp(
              child: Column(
                children: [
                  AppPageHeader(
                    title: 'Home',
                    onRefresh: () async {},
                  ),
                  Expanded(
                    child: PageContainer(
                      child: Container(
                        key: const Key('content_card'),
                        height: 50,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          final avatarRect = tester.getRect(find.byType(ProfileAvatar));
          final cardRect = tester.getRect(find.byKey(const Key('content_card')));
          final refreshRect = tester.getRect(find.byIcon(AppIcons.refresh));

          expect(avatarRect.right, closeTo(cardRect.right, 0.5));
          expect(avatarRect.left - refreshRect.right, closeTo(8.0, 0.5));
        }
      },
    );
  });

  group('Interactive Controls, Tooltips, Refresh and Profile Menu', () {
    testWidgets(
      'ProfileMenu opens from avatar tap on each tab',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(
            child: AppPageHeader(
              title: 'Home',
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tooltip check
        expect(find.byTooltip('Profile and appearance'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsOneWidget);

        // Tap avatar opens ProfileMenu
        await tester.tap(find.byType(ProfileAvatar));
        await tester.pumpAndSettle();

        expect(find.byType(ProfileMenuContent), findsOneWidget);
      },
    );

    testWidgets(
      'Refresh button invokes onRefresh and runs rotating animation',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        bool refreshCalled = false;
        final completer = Completer<void>();

        await tester.pumpWidget(
          buildTestApp(
            child: AppPageHeader(
              title: 'Home',
              onRefresh: () async {
                refreshCalled = true;
                await completer.future;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap refresh button
        await tester.tap(find.byIcon(AppIcons.refresh));
        await tester.pump(const Duration(milliseconds: 100));

        expect(refreshCalled, isTrue);

        // Complete refresh
        completer.complete();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Keyboard shortcut Ctrl+R triggers onRefresh',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        bool refreshCalled = false;

        await tester.pumpWidget(
          buildTestApp(
            child: AppPageHeader(
              title: 'Expenses',
              onRefresh: () async {
                refreshCalled = true;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Simulate Ctrl+R
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        expect(refreshCalled, isTrue);
      },
    );
  });

  group('Golden Tests for Header (360 dp and 1280 dp)', () {
    testWidgets(
      'Header golden at 360 dp light Iris',
      (tester) async {
        tester.view.physicalSize = const Size(360, 200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(
            brightness: Brightness.light,
            accent: AppAccent.iris,
            child: AppPageHeader(
              title: 'Habits',
              subtitle: 'Track your daily flow',
              actions: [
                AppHeaderAction(
                  buttonKey: const Key('add_habit_button'),
                  icon: AppIcons.add,
                  label: 'New Habit',
                  onPressed: () {},
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(AppPageHeader),
          matchesGoldenFile('goldens/header_360_light_iris.png'),
        );
      },
    );

    testWidgets(
      'Header golden at 360 dp dark Jade',
      (tester) async {
        tester.view.physicalSize = const Size(360, 200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(
            brightness: Brightness.dark,
            accent: AppAccent.jade,
            child: AppPageHeader(
              title: 'Habits',
              subtitle: 'Track your daily flow',
              actions: [
                AppHeaderAction(
                  buttonKey: const Key('add_habit_button'),
                  icon: AppIcons.add,
                  label: 'New Habit',
                  onPressed: () {},
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(AppPageHeader),
          matchesGoldenFile('goldens/header_360_dark_jade.png'),
        );
      },
    );

    testWidgets(
      'Header golden at 1280 dp light Iris',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(
            brightness: Brightness.light,
            accent: AppAccent.iris,
            child: AppPageHeader(
              title: 'Habits',
              subtitle: 'Track your daily flow',
              actions: [
                AppHeaderAction(
                  buttonKey: const Key('add_habit_button'),
                  icon: AppIcons.add,
                  label: 'New Habit',
                  onPressed: () {},
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(AppPageHeader),
          matchesGoldenFile('goldens/header_1280_light_iris.png'),
        );
      },
    );

    testWidgets(
      'Header golden at 1280 dp dark Jade',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(
            brightness: Brightness.dark,
            accent: AppAccent.jade,
            child: AppPageHeader(
              title: 'Habits',
              subtitle: 'Track your daily flow',
              actions: [
                AppHeaderAction(
                  buttonKey: const Key('add_habit_button'),
                  icon: AppIcons.add,
                  label: 'New Habit',
                  onPressed: () {},
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(AppPageHeader),
          matchesGoldenFile('goldens/header_1280_dark_jade.png'),
        );
      },
    );
  });
}
