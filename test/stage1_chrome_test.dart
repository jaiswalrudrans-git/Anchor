import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anchor/core/constants/dimens.dart';
import 'package:anchor/core/constants/theme.dart';
import 'package:anchor/core/design/app_icons.dart';
import 'package:anchor/screens/main_shell.dart';
import 'package:anchor/widgets/layout/app_page_header.dart';
import 'package:anchor/widgets/layout/large_title_header.dart';
import 'package:anchor/widgets/navigation/floating_dock.dart';
import 'package:anchor/widgets/navigation/quick_add_button.dart';
import 'package:anchor/widgets/navigation/side_nav.dart';
import 'package:anchor/widgets/profile/profile_menu.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const testDestinations = [
    DockDestination(
      label: 'Home',
      icon: AppIcons.navHome,
      selectedIcon: AppIcons.navHomeSelected,
      key: Key('nav_tab_home'),
    ),
    DockDestination(
      label: 'Academics',
      icon: AppIcons.navAcademics,
      selectedIcon: AppIcons.navAcademicsSelected,
      key: Key('nav_tab_academics'),
    ),
    DockDestination(
      label: 'Expenses',
      icon: AppIcons.navExpenses,
      selectedIcon: AppIcons.navExpensesSelected,
      key: Key('nav_tab_expenses'),
    ),
    DockDestination(
      label: 'Habits',
      icon: AppIcons.navHabits,
      selectedIcon: AppIcons.navHabitsSelected,
      key: Key('nav_tab_habits'),
    ),
  ];

  group('Stage 1 - LargeTitleHeader Collapse Math & Consistency', () {
    test('Collapse progress, opacities, and hairline math at 0, 24, 48, 120', () {
      // Scroll 0: expanded
      final p0 = LargeTitleHeader.computeCollapseProgress(0);
      expect(p0, 0.0);
      expect(LargeTitleHeader.largeTitleOpacity(p0), 1.0);
      expect(LargeTitleHeader.slimTitleOpacity(p0), 0.0);
      expect(LargeTitleHeader.hairlineOpacity(p0), 0.0);

      // Scroll 24: halfway collapsed
      final p24 = LargeTitleHeader.computeCollapseProgress(24);
      expect(p24, 0.5);
      expect(LargeTitleHeader.largeTitleOpacity(p24), closeTo(0.2, 0.001));
      expect(LargeTitleHeader.slimTitleOpacity(p24), 0.0);
      expect(LargeTitleHeader.hairlineOpacity(p24), 0.0);

      // Scroll 48: collapsed
      final p48 = LargeTitleHeader.computeCollapseProgress(48);
      expect(p48, 1.0);
      expect(LargeTitleHeader.largeTitleOpacity(p48), 0.0);
      expect(LargeTitleHeader.slimTitleOpacity(p48), 1.0);
      expect(LargeTitleHeader.hairlineOpacity(p48), closeTo(1.0, 1e-6));

      // Scroll 120: clamped collapsed
      final p120 = LargeTitleHeader.computeCollapseProgress(120);
      expect(p120, 1.0);
      expect(LargeTitleHeader.largeTitleOpacity(p120), 0.0);
      expect(LargeTitleHeader.slimTitleOpacity(p120), 1.0);
      expect(LargeTitleHeader.hairlineOpacity(p120), closeTo(1.0, 1e-6));
    });

    testWidgets(
      'LargeTitleHeader collapses at scroll 0, 24, 48, 120 and keeps action x positions identical across all 4 tabs',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final tabs = [
          ('Good evening', 'Home', 'Sunday, 6 Dec', false),
          ('Academics', 'Academics', null, false),
          ('Expenses', 'Expenses', null, true),
          ('Habits', 'Habits', null, true),
        ];

        final expandedRefreshLefts = <double>[];
        final expandedAvatarLefts = <double>[];
        final collapsedRefreshLefts = <double>[];
        final collapsedAvatarLefts = <double>[];

        for (final (title, slim, subtitle, hasAction) in tabs) {
          final controller = ScrollController();
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: buildTheme(Brightness.light, AppAccent.iris),
                home: Scaffold(
                  body: CustomScrollView(
                    controller: controller,
                    slivers: [
                      LargeTitleHeader(
                        title: title,
                        slimTitle: slim,
                        subtitle: subtitle,
                        onRefresh: () async {},
                        actions: hasAction
                            ? [
                                AppHeaderAction(
                                  icon: AppIcons.add,
                                  label: title == 'Habits' ? 'New Habit' : 'Log',
                                  onPressed: () {},
                                ),
                              ]
                            : const [],
                      ),
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (_, i) => SizedBox(height: 80, child: Text('Row $i')),
                          childCount: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Scroll 0: expanded
          expandedRefreshLefts.add(
            tester.getRect(find.byKey(const Key('app_header_refresh_button'))).left,
          );
          expandedAvatarLefts.add(
            tester.getRect(find.byKey(const Key('app_header_avatar'))).left,
          );

          // Scroll 24
          controller.jumpTo(24);
          await tester.pump();
          expect(tester.takeException(), isNull);

          // Scroll 48
          controller.jumpTo(48);
          await tester.pump();
          collapsedRefreshLefts.add(
            tester.getRect(find.byKey(const Key('app_header_refresh_button'))).left,
          );
          collapsedAvatarLefts.add(
            tester.getRect(find.byKey(const Key('app_header_avatar'))).left,
          );

          // Scroll 120
          controller.jumpTo(120);
          await tester.pump();
          expect(
            tester.getRect(find.byKey(const Key('app_header_avatar'))).left,
            closeTo(collapsedAvatarLefts.last, 0.1),
          );
        }

        for (var i = 0; i < tabs.length; i++) {
          expect(expandedRefreshLefts[i], closeTo(expandedRefreshLefts[0], 0.5));
          expect(expandedAvatarLefts[i], closeTo(expandedAvatarLefts[0], 0.5));
          expect(collapsedRefreshLefts[i], closeTo(expandedRefreshLefts[0], 0.5));
          expect(collapsedAvatarLefts[i], closeTo(expandedAvatarLefts[0], 0.5));
        }
      },
    );

    testWidgets(
      'LargeTitleHeader renders without overflow at 320x568, 360x640, 412x915, 844x390 with textScale 1.3',
      (tester) async {
        final phoneSizes = [
          const Size(320, 568),
          const Size(360, 640),
          const Size(412, 915),
          const Size(844, 390),
        ];

        for (final size in phoneSizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: buildTheme(Brightness.light, AppAccent.iris),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.3),
                  ),
                  child: child!,
                ),
                home: Scaffold(
                  body: CustomScrollView(
                    slivers: [
                      LargeTitleHeader(
                        title: 'Good evening',
                        slimTitle: 'Home',
                        subtitle: 'Sunday, 6 Dec',
                        onRefresh: () async {},
                        actions: [
                          AppHeaderAction(
                            icon: AppIcons.add,
                            label: 'New Habit',
                            onPressed: () {},
                          ),
                        ],
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 600)),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );
  });

  group('Stage 1 - MainShell Greeting & Profile Menu across Tabs', () {
    testWidgets('Home greeting appears once on phone (< 600 dp)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildTheme(Brightness.light, AppAccent.iris),
            home: const MainShell(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Greeting appears once in LargeTitleHeader, not duplicated in body
      final greetingFinder = find.textContaining('Good ');
      expect(greetingFinder, findsOneWidget);
    });

    testWidgets('ProfileMenu opens from every tab on phone', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildTheme(Brightness.light, AppAccent.iris),
            home: const MainShell(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tabKeys = [
        const Key('nav_tab_home'),
        const Key('nav_tab_academics'),
        const Key('nav_tab_expenses'),
        const Key('nav_tab_habits'),
      ];

      for (final tabKey in tabKeys) {
        await tester.tap(find.byKey(tabKey));
        await tester.pumpAndSettle();

        final avatarFinder = find.byTooltip('Profile and appearance').first;
        await tester.tap(avatarFinder);
        await tester.pumpAndSettle();

        expect(find.byType(ProfileMenuContent), findsOneWidget);

        // Dismiss sheet
        Navigator.of(tester.element(find.byType(ProfileMenuContent))).pop();
        await tester.pumpAndSettle();
      }
    });
  });

  group('Stage 1 - Chrome Goldens (Dock & Sidebar/Rail)', () {
    Widget buildDockHarness({
      required Brightness brightness,
      required AppAccent accent,
      required int selectedIndex,
    }) {
      return ProviderScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(brightness, accent),
          home: Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.dockMarginHorizontal,
                  vertical: 28,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FloatingDock(
                        destinations: testDestinations,
                        selectedIndex: selectedIndex,
                        onSelected: (_) {},
                      ),
                    ),
                    const SizedBox(width: AppDimens.dockGap),
                    QuickAddButton(onPressed: () {}),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    for (final selected in [0, 1, 2, 3]) {
      testWidgets('Dock golden light Iris tab $selected', (tester) async {
        tester.view.physicalSize = const Size(390, 140);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildDockHarness(
            brightness: Brightness.light,
            accent: AppAccent.iris,
            selectedIndex: selected,
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/dock_light_iris_tab_$selected.png'),
        );
      });
    }

    testWidgets('Dock golden dark Jade tab 0', (tester) async {
      tester.view.physicalSize = const Size(390, 140);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        buildDockHarness(
          brightness: Brightness.dark,
          accent: AppAccent.jade,
          selectedIndex: 0,
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/dock_dark_jade_tab_0.png'),
      );
    });

    testWidgets('Sidebar golden light Iris full & dark Jade rail', (tester) async {
      tester.view.physicalSize = const Size(300, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.light, AppAccent.iris),
            home: Scaffold(
              body: SideNav(
                destinations: testDestinations,
                selectedIndex: 0,
                onSelected: (_) {},
                onQuickAdd: () {},
                onToggleCollapse: () {},
                canCollapse: true,
                isCollapsed: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(SideNav),
        matchesGoldenFile('goldens/sidebar_light_iris.png'),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.dark, AppAccent.jade),
            home: Scaffold(
              body: SideNav(
                destinations: testDestinations,
                selectedIndex: 2,
                onSelected: (_) {},
                onQuickAdd: () {},
                onToggleCollapse: () {},
                canCollapse: false,
                isCollapsed: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(SideNav),
        matchesGoldenFile('goldens/rail_dark_jade.png'),
      );
    });
  });
}
