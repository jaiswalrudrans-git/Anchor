import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anchor/core/constants/motion.dart';
import 'package:anchor/core/constants/theme.dart';
import 'package:anchor/core/design/app_icons.dart';
import 'package:anchor/core/design/shapes.dart';
import 'package:anchor/widgets/app_card.dart';
import 'package:anchor/widgets/motion/animated_checkbox.dart';
import 'package:anchor/widgets/motion/animated_progress_bar.dart';
import 'package:anchor/widgets/tag.dart';
import 'package:anchor/widgets/typography/hero_number.dart';

Future<void> _loadManropeForTests() async {
  final loader = FontLoader('Manrope');
  final weights = [
    'assets/fonts/Manrope-Light.ttf',
    'assets/fonts/Manrope-Regular.ttf',
    'assets/fonts/Manrope-Medium.ttf',
    'assets/fonts/Manrope-SemiBold.ttf',
    'assets/fonts/Manrope-Bold.ttf',
  ];
  for (final path in weights) {
    final bytes = File(path).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 0: Typography & Tabular Figures', () {
    test('Manrope font files exist and OFL license is bundled', () {
      for (final f in [
        'assets/fonts/Manrope-Light.ttf',
        'assets/fonts/Manrope-Regular.ttf',
        'assets/fonts/Manrope-Medium.ttf',
        'assets/fonts/Manrope-SemiBold.ttf',
        'assets/fonts/Manrope-Bold.ttf',
        'assets/fonts/OFL-Manrope.txt',
      ]) {
        expect(File(f).existsSync(), isTrue, reason: 'Missing $f');
      }
    });

    testWidgets('Manrope tabular figures render 1111 and 0000 with equal width', (
      tester,
    ) async {
      await _loadManropeForTests();

      const style = TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 44,
        fontWeight: FontWeight.w300,
        fontFeatures: AppTypography.tabularFigures,
      );

      final p1 = TextPainter(
        text: const TextSpan(text: '1111', style: style),
        textDirection: TextDirection.ltr,
      )..layout();

      final p0 = TextPainter(
        text: const TextSpan(text: '0000', style: style),
        textDirection: TextDirection.ltr,
      )..layout();

      expect(
        (p1.width - p0.width).abs(),
        lessThan(0.5),
        reason:
            'Manrope tabular figures width mismatch: 1111=${p1.width}, 0000=${p0.width}',
      );
    });
  });

  group('Stage 0: Token Contrast & Theme Matrix (7 accents x 2 modes)', () {
    test('All 7 accents x light/dark build cleanly and meet contrast rules', () {
      for (final accent in AppAccent.values) {
        for (final brightness in Brightness.values) {
          final theme = buildTheme(brightness, accent);
          final p = theme.extension<AppPalette>()!;
          final t = theme.extension<AppTextTokens>()!;

          expect(theme.textTheme.bodyMedium?.fontFamily, 'Manrope');
          expect(t.hero.fontFamily, 'Manrope');

          // textPrimary on bg and card >= 4.5
          expect(
            ContrastHelper.contrastRatio(p.textPrimary, p.bg),
            greaterThanOrEqualTo(4.5),
            reason: '$accent $brightness textPrimary on bg',
          );
          expect(
            ContrastHelper.contrastRatio(p.textPrimary, p.card),
            greaterThanOrEqualTo(4.5),
            reason: '$accent $brightness textPrimary on card',
          );

          // textSecondary on bg and card >= 4.5
          expect(
            ContrastHelper.contrastRatio(p.textSecondary, p.bg),
            greaterThanOrEqualTo(4.5),
            reason: '$accent $brightness textSecondary on bg',
          );
          expect(
            ContrastHelper.contrastRatio(p.textSecondary, p.card),
            greaterThanOrEqualTo(4.5),
            reason: '$accent $brightness textSecondary on card',
          );

          // onAccent on accent >= 4.5
          expect(
            ContrastHelper.contrastRatio(p.onAccent, p.accent),
            greaterThanOrEqualTo(4.5),
            reason: '$accent $brightness onAccent on accent',
          );

          // accent on bg >= 3.0
          expect(
            ContrastHelper.contrastRatio(p.accent, p.bg),
            greaterThanOrEqualTo(3.0),
            reason: '$accent $brightness accent on bg',
          );

          // hairline visible but faint (1.05 .. 2.0 against bg)
          final crHairline = ContrastHelper.contrastRatio(p.hairline, p.bg);
          expect(
            crHairline,
            inInclusiveRange(1.05, 2.0),
            reason: '$accent $brightness hairline on bg ($crHairline)',
          );
        }
      }
    });

    test('Data colors meet >= 3.0 (or documented >= 2.5 text-paired exceptions)', () {
      // Exceptions in light mode where soft hues sit between 2.5 and 3.0
      // and are always paired with printed numeric/category text labels:
      const lightTextPairedExceptions = {
        'dataCaution',
        'catFood',
        'catGym',
        'dataGoal',
      };

      for (final brightness in Brightness.values) {
        final p = brightness == Brightness.light
            ? AppPalette.light(AppAccent.iris)
            : AppPalette.dark(AppAccent.iris);

        final dataTokens = <String, Color>{
          'dataSpent': p.dataSpent,
          'dataLeft': p.dataLeft,
          'dataCaution': p.dataCaution,
          'catFood': p.catFood,
          'catTravel': p.catTravel,
          'catStudy': p.catStudy,
          'catGym': p.catGym,
          'catPersonal': p.catPersonal,
          'catGeneral': p.catGeneral,
          'dataGoal': p.dataGoal,
          'dataCredit': p.dataCredit,
        };

        for (final entry in dataTokens.entries) {
          final cr = ContrastHelper.contrastRatio(entry.value, p.card);
          final minRequired =
              (brightness == Brightness.light &&
                  lightTextPairedExceptions.contains(entry.key))
              ? 2.5
              : 3.0;
          expect(
            cr,
            greaterThanOrEqualTo(minRequired),
            reason:
                '$brightness ${entry.key} contrast vs card is $cr (< $minRequired)',
          );
        }
      }
    });
  });

  group('Stage 0: Guards (No Inter, No Icons. in core/widgets)', () {
    test('No Inter references remain in lib/ or pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('family: Inter'), isFalse);

      for (final file in Directory('lib').listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final content = file.readAsStringSync();
        expect(
          RegExp(r'\bInter\b').hasMatch(content),
          isFalse,
          reason: 'Found Inter reference in ${file.path}',
        );
      }
    });

    test('No Material Icons. usage in lib/core/ or lib/widgets/', () {
      for (final dirPath in ['lib/core', 'lib/widgets']) {
        for (final file in Directory(dirPath).listSync(recursive: true)) {
          if (file is! File || !file.path.endsWith('.dart')) continue;
          final lines = file.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];
            if (line.trimLeft().startsWith('//')) continue;
            expect(
              RegExp(r'\bIcons\.').hasMatch(line),
              isFalse,
              reason: 'Found Icons. in ${file.path}:${i + 1}: $line',
            );
          }
        }
      }
    });
  });

  group('Stage 0: Shapes & Motion', () {
    test('AppShapes uses RoundedSuperellipseBorder', () {
      expect(AppShapes.squircle(24), isA<RoundedSuperellipseBorder>());
      expect(AppShapes.cardShape, isA<RoundedSuperellipseBorder>());
      expect(AppShapes.sheetShape, isA<RoundedSuperellipseBorder>());
    });

    test('SpringCurve starts at 0, ends at 1, and stays bounded', () {
      for (final spring in [Springs.gentle, Springs.snappy, Springs.bouncy]) {
        final curve = spring.curve;
        expect(curve.transform(0.0), 0.0);
        expect(curve.transform(1.0), 1.0);
        for (var i = 1; i < 20; i++) {
          final v = curve.transform(i / 20.0);
          expect(v, inInclusiveRange(0.0, 1.25));
        }
      }
    });
  });

  group('Stage 0: Style Gallery Goldens', () {
    Widget buildGallery(Brightness brightness, AppAccent accent) {
      final theme = buildTheme(brightness, accent);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: Builder(
          builder: (context) {
            final p = context.palette;
            final t = context.text;
            return Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Display Title', style: t.display),
                    const SizedBox(height: 8),
                    const HeroNumber(
                      '12,450',
                      unit: '₹',
                      label: 'Left this month',
                      accent: true,
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      header: Text('Surface & Controls', style: t.headline),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Body text in Manrope.', style: t.body),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              ElevatedButton(
                                onPressed: () {},
                                child: const Text('Primary'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () {},
                                child: const Text('Secondary'),
                              ),
                              const SizedBox(width: 8),
                              const AnimatedCheckbox(value: true),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const AnimatedProgressBar(value: 0.65),
                          const SizedBox(height: 12),
                          const Wrap(
                            spacing: 8,
                            children: [
                              Tag(label: 'Food', icon: AppIcons.catFood),
                              Tag(label: 'Study', icon: AppIcons.catStudy),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const TextField(
                            decoration: InputDecoration(
                              hintText: 'Add a note...',
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppCard.tonal(
                            child: Row(
                              children: [
                                Icon(AppIcons.bell, color: p.accent, size: 18),
                                const SizedBox(width: 8),
                                Text('Tonal nested row', style: t.bodyStrong),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    for (final combo in [
      (Brightness.light, AppAccent.iris, 'style_gallery_light_iris.png'),
      (Brightness.dark, AppAccent.jade, 'style_gallery_dark_jade.png'),
    ]) {
      testWidgets('golden ${combo.$3}', (tester) async {
        await _loadManropeForTests();
        await tester.binding.setSurfaceSize(const Size(420, 760));
        await tester.pumpWidget(buildGallery(combo.$1, combo.$2));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile('goldens/${combo.$3}'),
        );
      });
    }
  });
}
