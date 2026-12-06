import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:window_manager/window_manager.dart';

import 'dimens.dart';
import '../design/shapes.dart';

// =============================================================================
// 1. ACCENT ENUM & CONTRAST CALCULATION
// =============================================================================

enum AppAccent {
  iris('iris', 'Iris', Color(0xFF6D54DB), Color(0xFFA28DF0)),
  jade('jade', 'Jade', Color(0xFF1A8F69), Color(0xFF49CE9E)),
  ember('ember', 'Ember', Color(0xFFC85038), Color(0xFFF28A74)),
  saffron('saffron', 'Saffron', Color(0xFFB5780E), Color(0xFFEAB950)),
  rose('rose', 'Rose', Color(0xFFC24974), Color(0xFFF28CAE)),
  lagoon('lagoon', 'Lagoon', Color(0xFF168A95), Color(0xFF57C7D1)),
  plum('plum', 'Plum', Color(0xFF9646A8), Color(0xFFCE90DF));

  final String id;
  final String displayName;
  final Color lightColor;
  final Color darkColor;

  const AppAccent(this.id, this.displayName, this.lightColor, this.darkColor);

  Color colorFor(Brightness brightness) =>
      brightness == Brightness.light ? lightColor : darkColor;

  static AppAccent fromId(String? id) {
    if (id == null) return AppAccent.iris;
    return AppAccent.values.firstWhere(
      (a) => a.id.toLowerCase() == id.trim().toLowerCase(),
      orElse: () => AppAccent.iris,
    );
  }
}

/// WCAG 2.1 relative luminance and contrast calculations.
class ContrastHelper {
  ContrastHelper._();

  static double _channelToLinear(double val) {
    return val <= 0.04045
        ? val / 12.92
        : math.pow((val + 0.055) / 1.055, 2.4).toDouble();
  }

  static double relativeLuminance(Color color) {
    final r = _channelToLinear(color.r);
    final g = _channelToLinear(color.g);
    final b = _channelToLinear(color.b);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  static double contrastRatio(Color c1, Color c2) {
    final l1 = relativeLuminance(c1);
    final l2 = relativeLuminance(c2);
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Automatically picks `#FFFFFF` or `#111111` for >= 4.5:1 WCAG contrast against [accent].
  static Color onAccent(Color accent) {
    const white = Color(0xFFFFFFFF);
    const darkText = Color(0xFF111111);

    final crWhite = contrastRatio(accent, white);
    final crDark = contrastRatio(accent, darkText);

    if (crWhite >= 4.5 && crDark < 4.5) return white;
    if (crDark >= 4.5 && crWhite < 4.5) return darkText;
    return crWhite >= crDark ? white : darkText;
  }
}

// =============================================================================
// 2. THEME EXTENSION: AppPalette
// =============================================================================

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  // Neutrals
  final Color background;
  final Color card;
  final Color cardRaised;
  final Color fill;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  // Design-system aliases
  Color get bg => background;
  Color get hairline => border;
  Color get textTertiary => textMuted;

  // Accent
  final Color accent;
  final Color accentSoft;
  final Color onAccent;

  // Segment / Pill selection tokens
  final Color selectedFill;
  final Color onSelected;

  // Disabled & Scrim tokens
  final Color disabledForeground;
  final Color disabledFill;
  final Color scrim;

  // Semantic
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color onDanger;

  // Data Colors (independent of chosen accent)
  final Color dataSpent;
  final Color dataLeft;
  final Color dataCaution;
  final Color catFood;
  final Color catTravel;
  final Color catStudy;
  final Color catGym;
  final Color catPersonal;
  final Color catGeneral;
  final Color dataGoal;
  final Color dataCredit;

  const AppPalette({
    required this.background,
    required this.card,
    required this.cardRaised,
    required this.fill,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.selectedFill,
    required this.onSelected,
    required this.disabledForeground,
    required this.disabledFill,
    required this.scrim,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.onDanger,
    required this.dataSpent,
    required this.dataLeft,
    required this.dataCaution,
    required this.catFood,
    required this.catTravel,
    required this.catStudy,
    required this.catGym,
    required this.catPersonal,
    required this.catGeneral,
    required this.dataGoal,
    required this.dataCredit,
  });

  /// Convenience getter determining whether the palette represents dark mode.
  bool get isDark => ContrastHelper.relativeLuminance(background) < 0.2;

  /// Returns the corresponding category color token for a given category name.
  Color categoryColor(String? category) {
    if (category == null) return catGeneral;
    final cat = category.trim().toLowerCase();
    if (cat.contains('food')) return catFood;
    if (cat.contains('travel') || cat.contains('transport')) return catTravel;
    if (cat.contains('study') || cat.contains('college')) return catStudy;
    if (cat.contains('gym') || cat.contains('diet')) return catGym;
    if (cat.contains('personal') || cat.contains('recharge')) return catPersonal;
    return catGeneral;
  }

  /// Soft shadows for light mode top-level cards and floating elements.
  /// Dark mode relies on tonal lift (`card` vs `bg`) with zero shadow.
  List<BoxShadow> get shadowSoft => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0A1B1A18),
            offset: Offset(0, 1),
            blurRadius: 2,
          ),
          BoxShadow(
            color: Color(0x0F1B1A18),
            offset: Offset(0, 10),
            blurRadius: 28,
          ),
        ];

  /// Slightly stronger shadow for sheets, popovers, and floating dock in light mode.
  List<BoxShadow> get shadowPop => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0F1B1A18),
            offset: Offset(0, 2),
            blurRadius: 6,
          ),
          BoxShadow(
            color: Color(0x141B1A18),
            offset: Offset(0, 14),
            blurRadius: 34,
          ),
        ];

  factory AppPalette.light(AppAccent appAccent) {
    final accentCol = appAccent.lightColor;
    final bg = Color.alphaBlend(
      accentCol.withValues(alpha: 0.03),
      const Color(0xFFF6F4F1),
    );
    final cardBg = Color.alphaBlend(
      accentCol.withValues(alpha: 0.03),
      const Color(0xFFFFFFFF),
    );
    final cardRaisedBg = Color.alphaBlend(
      accentCol.withValues(alpha: 0.03),
      const Color(0xFFFFFFFF),
    );
    final fillBg = Color.alphaBlend(
      accentCol.withValues(alpha: 0.03),
      const Color(0xFFEEEBE6),
    );
    const successCol = Color(0xFF2E9968);
    const warningCol = Color(0xFFCC8A14);
    const dangerCol = Color(0xFFCC4A4A);

    return AppPalette(
      background: bg,
      card: cardBg,
      cardRaised: cardRaisedBg,
      fill: fillBg,
      border: const Color(0xFFE6E2DC),
      textPrimary: const Color(0xFF1B1A18),
      textSecondary: const Color(0xFF6C6862),
      textMuted: const Color(0xFFA09B93),
      accent: accentCol,
      accentSoft: Color.alphaBlend(accentCol.withValues(alpha: 0.12), cardBg),
      onAccent: ContrastHelper.onAccent(accentCol),
      selectedFill: accentCol,
      onSelected: ContrastHelper.onAccent(accentCol),
      disabledForeground: const Color(0x611B1A18),
      disabledFill: const Color(0x1F1B1A18),
      scrim: const Color(0x881B1A18),
      success: successCol,
      successSoft: Color.alphaBlend(successCol.withValues(alpha: 0.12), cardBg),
      warning: warningCol,
      warningSoft: Color.alphaBlend(warningCol.withValues(alpha: 0.12), cardBg),
      danger: dangerCol,
      dangerSoft: Color.alphaBlend(dangerCol.withValues(alpha: 0.12), cardBg),
      onDanger: const Color(0xFFFFFFFF),
      dataSpent: const Color(0xFFDC5A5F),
      dataLeft: const Color(0xFF2E9E7C),
      dataCaution: const Color(0xFFC48814),
      catFood: const Color(0xFFDE8232),
      catTravel: const Color(0xFF2A9DAB),
      catStudy: const Color(0xFF5F85E6),
      catGym: const Color(0xFF55A86A),
      catPersonal: const Color(0xFFD4679A),
      catGeneral: const Color(0xFF8C7DCB),
      dataGoal: const Color(0xFFBC8D20),
      dataCredit: const Color(0xFF6468D6),
    );
  }

  factory AppPalette.dark(AppAccent appAccent) {
    final accentCol = appAccent.darkColor;
    final bg = Color.alphaBlend(
      accentCol.withValues(alpha: 0.04),
      const Color(0xFF131211),
    );
    final cardBg = Color.alphaBlend(
      accentCol.withValues(alpha: 0.04),
      const Color(0xFF1C1B19),
    );
    final cardRaisedBg = Color.alphaBlend(
      accentCol.withValues(alpha: 0.04),
      const Color(0xFF252320),
    );
    final fillBg = Color.alphaBlend(
      accentCol.withValues(alpha: 0.04),
      const Color(0xFF2C2A27),
    );
    const successCol = Color(0xFF4EC28B);
    const warningCol = Color(0xFFE8B048);
    const dangerCol = Color(0xFFF27E7E);

    // Debug assertion ensuring dark neutrals are dark
    assert(() {
      final bgLum = ContrastHelper.relativeLuminance(bg);
      final cardLum = ContrastHelper.relativeLuminance(cardBg);
      assert(
        bgLum < 0.1,
        'Dark palette background luminance ($bgLum) must be < 0.1',
      );
      assert(
        cardLum < 0.1,
        'Dark palette card luminance ($cardLum) must be < 0.1',
      );
      return true;
    }());

    return AppPalette(
      background: bg,
      card: cardBg,
      cardRaised: cardRaisedBg,
      fill: fillBg,
      border: const Color(0xFF302E2A),
      textPrimary: const Color(0xFFF3F0EB),
      textSecondary: const Color(0xFFA7A29A),
      textMuted: const Color(0xFF6E6963),
      accent: accentCol,
      accentSoft: Color.alphaBlend(accentCol.withValues(alpha: 0.18), cardBg),
      onAccent: ContrastHelper.onAccent(accentCol),
      selectedFill: accentCol,
      onSelected: ContrastHelper.onAccent(accentCol),
      disabledForeground: const Color(0x61F3F0EB),
      disabledFill: const Color(0x14F3F0EB),
      scrim: const Color(0x99000000),
      success: successCol,
      successSoft: Color.alphaBlend(successCol.withValues(alpha: 0.18), cardBg),
      warning: warningCol,
      warningSoft: Color.alphaBlend(warningCol.withValues(alpha: 0.18), cardBg),
      danger: dangerCol,
      dangerSoft: Color.alphaBlend(dangerCol.withValues(alpha: 0.18), cardBg),
      onDanger: const Color(0xFFFFFFFF),
      dataSpent: const Color(0xFFF27E82),
      dataLeft: const Color(0xFF4CC9A1),
      dataCaution: const Color(0xFFEDB84F),
      catFood: const Color(0xFFF5A25F),
      catTravel: const Color(0xFF5FC3CE),
      catStudy: const Color(0xFF8AA6F5),
      catGym: const Color(0xFF7CC68D),
      catPersonal: const Color(0xFFF28FB6),
      catGeneral: const Color(0xFFB2A7EB),
      dataGoal: const Color(0xFFE9BF57),
      dataCredit: const Color(0xFF8E92F2),
    );
  }

  @override
  AppPalette copyWith({
    Color? background,
    Color? card,
    Color? cardRaised,
    Color? fill,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? selectedFill,
    Color? onSelected,
    Color? disabledForeground,
    Color? disabledFill,
    Color? scrim,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? onDanger,
    Color? dataSpent,
    Color? dataLeft,
    Color? dataCaution,
    Color? catFood,
    Color? catTravel,
    Color? catStudy,
    Color? catGym,
    Color? catPersonal,
    Color? catGeneral,
    Color? dataGoal,
    Color? dataCredit,
  }) {
    return AppPalette(
      background: background ?? this.background,
      card: card ?? this.card,
      cardRaised: cardRaised ?? this.cardRaised,
      fill: fill ?? this.fill,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccent: onAccent ?? this.onAccent,
      selectedFill: selectedFill ?? this.selectedFill,
      onSelected: onSelected ?? this.onSelected,
      disabledForeground: disabledForeground ?? this.disabledForeground,
      disabledFill: disabledFill ?? this.disabledFill,
      scrim: scrim ?? this.scrim,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      onDanger: onDanger ?? this.onDanger,
      dataSpent: dataSpent ?? this.dataSpent,
      dataLeft: dataLeft ?? this.dataLeft,
      dataCaution: dataCaution ?? this.dataCaution,
      catFood: catFood ?? this.catFood,
      catTravel: catTravel ?? this.catTravel,
      catStudy: catStudy ?? this.catStudy,
      catGym: catGym ?? this.catGym,
      catPersonal: catPersonal ?? this.catPersonal,
      catGeneral: catGeneral ?? this.catGeneral,
      dataGoal: dataGoal ?? this.dataGoal,
      dataCredit: dataCredit ?? this.dataCredit,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardRaised: Color.lerp(cardRaised, other.cardRaised, t)!,
      fill: Color.lerp(fill, other.fill, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      selectedFill: Color.lerp(selectedFill, other.selectedFill, t)!,
      onSelected: Color.lerp(onSelected, other.onSelected, t)!,
      disabledForeground: Color.lerp(
        disabledForeground,
        other.disabledForeground,
        t,
      )!,
      disabledFill: Color.lerp(disabledFill, other.disabledFill, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      dataSpent: Color.lerp(dataSpent, other.dataSpent, t)!,
      dataLeft: Color.lerp(dataLeft, other.dataLeft, t)!,
      dataCaution: Color.lerp(dataCaution, other.dataCaution, t)!,
      catFood: Color.lerp(catFood, other.catFood, t)!,
      catTravel: Color.lerp(catTravel, other.catTravel, t)!,
      catStudy: Color.lerp(catStudy, other.catStudy, t)!,
      catGym: Color.lerp(catGym, other.catGym, t)!,
      catPersonal: Color.lerp(catPersonal, other.catPersonal, t)!,
      catGeneral: Color.lerp(catGeneral, other.catGeneral, t)!,
      dataGoal: Color.lerp(dataGoal, other.dataGoal, t)!,
      dataCredit: Color.lerp(dataCredit, other.dataCredit, t)!,
    );
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get palette {
    final p = Theme.of(this).extension<AppPalette>();
    return p ?? AppPalette.light(AppAccent.iris);
  }
}

// =============================================================================
// 3. TYPOGRAPHY & TABULAR FIGURES
// =============================================================================

class AppTypography {
  AppTypography._();

  static const String fontFamily = 'Manrope';
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static TextTheme buildTextTheme(AppPalette palette) {
    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 44,
        height: 48 / 44,
        fontWeight: FontWeight.w300,
        letterSpacing: -1.2,
        color: palette.textPrimary,
      ),
      displayMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 32,
        height: 38 / 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        color: palette.textPrimary,
      ),
      displaySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: palette.textPrimary,
      ),
      headlineLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: palette.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 17,
        height: 24 / 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: palette.textPrimary,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 17,
        height: 24 / 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: palette.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: palette.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 17,
        height: 24 / 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: palette.textPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w400,
        color: palette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w400,
        color: palette.textPrimary,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: palette.textPrimary,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 11,
        height: 14 / 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: palette.textTertiary,
      ),
    );
  }
}

/// Design-system text tokens accessed via `context.text.*`.
@immutable
class AppTextTokens extends ThemeExtension<AppTextTokens> {
  final TextStyle hero;
  final TextStyle display;
  final TextStyle title;
  final TextStyle headline;
  final TextStyle body;
  final TextStyle bodyStrong;
  final TextStyle label;
  final TextStyle caption;
  final TextStyle micro;

  const AppTextTokens({
    required this.hero,
    required this.display,
    required this.title,
    required this.headline,
    required this.body,
    required this.bodyStrong,
    required this.label,
    required this.caption,
    required this.micro,
  });

  factory AppTextTokens.fromPalette(AppPalette palette) {
    const family = AppTypography.fontFamily;
    return AppTextTokens(
      hero: TextStyle(
        fontFamily: family,
        fontSize: 44,
        height: 48 / 44,
        fontWeight: FontWeight.w300,
        letterSpacing: -1.2,
        color: palette.textPrimary,
        fontFeatures: AppTypography.tabularFigures,
      ),
      display: TextStyle(
        fontFamily: family,
        fontSize: 32,
        height: 38 / 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        color: palette.textPrimary,
      ),
      title: TextStyle(
        fontFamily: family,
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: palette.textPrimary,
      ),
      headline: TextStyle(
        fontFamily: family,
        fontSize: 17,
        height: 24 / 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: palette.textPrimary,
      ),
      body: TextStyle(
        fontFamily: family,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w400,
        color: palette.textPrimary,
      ),
      bodyStrong: TextStyle(
        fontFamily: family,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      label: TextStyle(
        fontFamily: family,
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: palette.textPrimary,
      ),
      caption: TextStyle(
        fontFamily: family,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
      micro: TextStyle(
        fontFamily: family,
        fontSize: 11,
        height: 14 / 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: palette.textTertiary,
      ),
    );
  }

  @override
  AppTextTokens copyWith({
    TextStyle? hero,
    TextStyle? display,
    TextStyle? title,
    TextStyle? headline,
    TextStyle? body,
    TextStyle? bodyStrong,
    TextStyle? label,
    TextStyle? caption,
    TextStyle? micro,
  }) {
    return AppTextTokens(
      hero: hero ?? this.hero,
      display: display ?? this.display,
      title: title ?? this.title,
      headline: headline ?? this.headline,
      body: body ?? this.body,
      bodyStrong: bodyStrong ?? this.bodyStrong,
      label: label ?? this.label,
      caption: caption ?? this.caption,
      micro: micro ?? this.micro,
    );
  }

  @override
  AppTextTokens lerp(ThemeExtension<AppTextTokens>? other, double t) {
    if (other is! AppTextTokens) return this;
    return AppTextTokens(
      hero: TextStyle.lerp(hero, other.hero, t)!,
      display: TextStyle.lerp(display, other.display, t)!,
      title: TextStyle.lerp(title, other.title, t)!,
      headline: TextStyle.lerp(headline, other.headline, t)!,
      body: TextStyle.lerp(body, other.body, t)!,
      bodyStrong: TextStyle.lerp(bodyStrong, other.bodyStrong, t)!,
      label: TextStyle.lerp(label, other.label, t)!,
      caption: TextStyle.lerp(caption, other.caption, t)!,
      micro: TextStyle.lerp(micro, other.micro, t)!,
    );
  }
}

extension AppTextX on BuildContext {
  AppTextTokens get text {
    final t = Theme.of(this).extension<AppTextTokens>();
    return t ?? AppTextTokens.fromPalette(palette);
  }
}

// =============================================================================
// 4. THEME BUILDER
// =============================================================================

ThemeData buildTheme(Brightness brightness, AppAccent accent) {
  final isLight = brightness == Brightness.light;
  final palette = isLight ? AppPalette.light(accent) : AppPalette.dark(accent);
  final textTheme = AppTypography.buildTextTheme(palette);
  final textTokens = AppTextTokens.fromPalette(palette);

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: palette.accent,
    onPrimary: palette.onAccent,
    primaryContainer: palette.accentSoft,
    onPrimaryContainer: palette.accent,
    secondary: palette.accentSoft,
    onSecondary: palette.accent,
    secondaryContainer: palette.accentSoft,
    onSecondaryContainer: palette.accent,
    tertiary: palette.accent,
    onTertiary: palette.onAccent,
    tertiaryContainer: palette.accentSoft,
    onTertiaryContainer: palette.accent,
    error: palette.danger,
    onError: isLight ? const Color(0xFFFFFFFF) : palette.onAccent,
    errorContainer: palette.dangerSoft,
    onErrorContainer: palette.danger,
    surface: palette.background,
    onSurface: palette.textPrimary,
    onSurfaceVariant: palette.textSecondary,
    surfaceDim: palette.card,
    surfaceBright: palette.cardRaised,
    surfaceContainerLowest: palette.background,
    surfaceContainerLow: palette.card,
    surfaceContainer: palette.card,
    surfaceContainerHigh: palette.cardRaised,
    surfaceContainerHighest: palette.cardRaised,
    outline: palette.textMuted,
    outlineVariant: palette.border,
    shadow: isLight ? const Color(0x14000000) : const Color(0x00000000),
    scrim: palette.scrim,
    inverseSurface: isLight ? const Color(0xFF17171A) : const Color(0xFFF4F4F5),
    onInverseSurface: isLight
        ? const Color(0xFFEDEDED)
        : const Color(0xFF111111),
    inversePrimary: isLight ? accent.darkColor : accent.lightColor,
    surfaceTint: Colors.transparent,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: palette.background,
    canvasColor: palette.background,
    cardColor: palette.card,
    dividerColor: palette.border,
    disabledColor: palette.disabledForeground,
    hintColor: palette.textMuted,
    colorScheme: colorScheme,
    fontFamily: AppTypography.fontFamily,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    extensions: [palette, textTokens],
    splashFactory: NoSplash.splashFactory,
    splashColor: palette.accent.withValues(alpha: 0.12),
    highlightColor: Colors.transparent,

    // Icon Themes
    iconTheme: IconThemeData(color: palette.textPrimary, size: 24),
    primaryIconTheme: IconThemeData(color: palette.textPrimary, size: 24),

    // Text Selection
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: palette.accent,
      selectionColor: palette.accent.withValues(alpha: 0.35),
      selectionHandleColor: palette.accent,
    ),

    // App Bar
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      iconTheme: IconThemeData(color: palette.textPrimary, size: 22),
      actionsIconTheme: IconThemeData(color: palette.textPrimary, size: 22),
      systemOverlayStyle: isLight
          ? SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: palette.background,
              systemNavigationBarIconBrightness: Brightness.dark,
            )
          : SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: palette.background,
              systemNavigationBarIconBrightness: Brightness.light,
            ),
      titleTextStyle: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
        letterSpacing: -0.2,
      ),
      shape: Border(
        bottom: BorderSide(color: palette.border, width: AppDimens.hairline),
      ),
    ),

    // Card (borderless, squircle 24)
    cardTheme: CardThemeData(
      color: palette.card,
      surfaceTintColor: Colors.transparent,
      elevation: AppDimens.elevationFlat,
      margin: EdgeInsets.zero,
      shape: AppShapes.cardShape,
    ),

    // List Tile
    listTileTheme: ListTileThemeData(
      iconColor: palette.textPrimary,
      textColor: palette.textPrimary,
      selectedColor: palette.accent,
      tileColor: Colors.transparent,
    ),

    // Expansion Tile
    expansionTileTheme: ExpansionTileThemeData(
      iconColor: palette.textPrimary,
      collapsedIconColor: palette.textSecondary,
      textColor: palette.textPrimary,
      collapsedTextColor: palette.textPrimary,
      backgroundColor: Colors.transparent,
      collapsedBackgroundColor: Colors.transparent,
      shape: const Border(),
      collapsedShape: const Border(),
    ),

    // Buttons (pill shapes, label typography)
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        disabledBackgroundColor: palette.disabledFill,
        disabledForegroundColor: palette.disabledForeground,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: AppShapes.buttonShape,
        textStyle: textTokens.label,
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.textPrimary,
        backgroundColor: palette.fill,
        disabledForegroundColor: palette.disabledForeground,
        elevation: 0,
        side: BorderSide.none,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: AppShapes.buttonShape,
        textStyle: textTokens.label,
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        disabledBackgroundColor: palette.disabledFill,
        disabledForegroundColor: palette.disabledForeground,
        elevation: 0,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: AppShapes.buttonShape,
        textStyle: textTokens.label,
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.accent,
        disabledForegroundColor: palette.disabledForeground,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: AppShapes.buttonShape,
        textStyle: textTokens.label,
      ),
    ),

    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: palette.textPrimary,
        disabledForegroundColor: palette.disabledForeground,
      ),
    ),

    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.accent,
      foregroundColor: palette.onAccent,
      elevation: 0,
      shape: AppShapes.buttonShape,
    ),

    // Segmented Button
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.cardRaised;
          }
          return palette.fill;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.textPrimary;
          }
          return palette.textSecondary;
        }),
        iconColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.accent;
          }
          return palette.textSecondary;
        }),
        textStyle: WidgetStateProperty.all(textTokens.label),
        side: WidgetStateProperty.all(BorderSide.none),
        shape: WidgetStateProperty.all(AppShapes.buttonShape),
      ),
    ),

    // Chips (tonal pills without borders)
    chipTheme: ChipThemeData(
      backgroundColor: palette.fill,
      deleteIconColor: palette.textSecondary,
      disabledColor: palette.disabledFill,
      selectedColor: palette.accentSoft,
      secondarySelectedColor: palette.accentSoft,
      shadowColor: Colors.transparent,
      selectedShadowColor: Colors.transparent,
      checkmarkColor: palette.accent,
      labelStyle: textTokens.label.copyWith(color: palette.textPrimary),
      secondaryLabelStyle: textTokens.label.copyWith(color: palette.accent),
      side: BorderSide.none,
      shape: AppShapes.chipShape,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),

    // Input / Form Decoration (fill, squircle 16, no border, 1.5px accent focus ring)
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: textTokens.body.copyWith(color: palette.textTertiary),
      labelStyle: textTokens.label.copyWith(color: palette.textSecondary),
      floatingLabelBehavior: FloatingLabelBehavior.never,
      helperStyle: textTokens.caption.copyWith(color: palette.textTertiary),
      errorStyle: textTokens.caption.copyWith(color: palette.danger),
      prefixIconColor: palette.textSecondary,
      suffixIconColor: palette.textSecondary,
      border: OutlineInputBorder(
        borderRadius: AppShapes.inputRadius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppShapes.inputRadius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppShapes.inputRadius,
        borderSide: BorderSide(color: palette.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppShapes.inputRadius,
        borderSide: BorderSide(color: palette.danger, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppShapes.inputRadius,
        borderSide: BorderSide(color: palette.danger, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: AppShapes.inputRadius,
        borderSide: BorderSide.none,
      ),
    ),

    // Checkbox (circular 22dp, accent fill, onAccent check)
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      side: BorderSide(color: palette.textTertiary, width: 1.5),
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return palette.accent;
        }
        return Colors.transparent;
      }),
      checkColor: WidgetStateProperty.all(palette.onAccent),
    ),

    // Radio
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return palette.accent;
        return palette.textTertiary;
      }),
    ),

    // Switch (capsule, accent when on)
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return palette.onAccent;
        return palette.cardRaised;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return palette.accent;
        return palette.fill;
      }),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),

    // Slider
    sliderTheme: SliderThemeData(
      activeTrackColor: palette.accent,
      inactiveTrackColor: palette.border,
      thumbColor: palette.accent,
      overlayColor: palette.accent.withValues(alpha: 0.14),
    ),

    // Progress Indicator
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.accent,
      linearTrackColor: palette.border,
      circularTrackColor: palette.border,
      refreshBackgroundColor: palette.cardRaised,
    ),

    // Dialog & Bottom Sheet (squircle 28, borderless)
    dialogTheme: DialogThemeData(
      backgroundColor: palette.cardRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: AppShapes.dialogShape,
      titleTextStyle: textTokens.title,
      contentTextStyle: textTokens.body.copyWith(color: palette.textSecondary),
    ),

    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.cardRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalBarrierColor: palette.scrim,
      showDragHandle: true,
      dragHandleSize: const Size(36, 5),
      dragHandleColor: palette.textTertiary.withValues(alpha: 0.4),
      shape: AppShapes.sheetShape,
    ),

    // Popup Menu & Menus
    popupMenuTheme: PopupMenuThemeData(
      color: palette.cardRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: palette.border, width: AppDimens.hairline),
        borderRadius: AppDimens.borderRadiusMd,
      ),
      textStyle: TextStyle(
        fontFamily: AppTypography.fontFamily,
        color: palette.textPrimary,
        fontSize: 14,
      ),
    ),

    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStateProperty.all(palette.cardRaised),
        surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
        elevation: WidgetStateProperty.all(4),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            side: BorderSide(color: palette.border, width: AppDimens.hairline),
            borderRadius: AppDimens.borderRadiusMd,
          ),
        ),
      ),
    ),

    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: TextStyle(
        fontFamily: AppTypography.fontFamily,
        color: palette.textPrimary,
        fontSize: 14,
      ),
      menuStyle: MenuStyle(
        backgroundColor: WidgetStateProperty.all(palette.cardRaised),
        surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
        elevation: WidgetStateProperty.all(4),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            side: BorderSide(color: palette.border, width: AppDimens.hairline),
            borderRadius: AppDimens.borderRadiusMd,
          ),
        ),
      ),
    ),

    // Date Picker & Time Picker
    datePickerTheme: DatePickerThemeData(
      backgroundColor: palette.cardRaised,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: palette.card,
      headerForegroundColor: palette.textPrimary,
      headerHeadlineStyle: TextStyle(
        fontFamily: AppTypography.fontFamily,
        color: palette.textPrimary,
        fontSize: 24,
        fontWeight: FontWeight.w600,
      ),
      headerHelpStyle: TextStyle(
        fontFamily: AppTypography.fontFamily,
        color: palette.textSecondary,
        fontSize: 12,
      ),
      dayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return palette.onAccent;
        if (states.contains(WidgetState.disabled)) return palette.textMuted;
        return palette.textPrimary;
      }),
      dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return palette.accent;
        return Colors.transparent;
      }),
      todayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return palette.onAccent;
        return palette.accent;
      }),
      todayBorder: BorderSide(color: palette.accent, width: 1.5),
      yearForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return palette.onAccent;
        return palette.textPrimary;
      }),
      yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return palette.accent;
        return Colors.transparent;
      }),
      dividerColor: palette.border,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: palette.border, width: AppDimens.hairline),
        borderRadius: AppDimens.borderRadiusLg,
      ),
      cancelButtonStyle: ButtonStyle(
        foregroundColor: WidgetStateProperty.all(palette.textSecondary),
      ),
      confirmButtonStyle: ButtonStyle(
        foregroundColor: WidgetStateProperty.all(palette.accent),
      ),
    ),

    timePickerTheme: TimePickerThemeData(
      backgroundColor: palette.cardRaised,
      hourMinuteTextColor: palette.textPrimary,
      hourMinuteColor: palette.card,
      dialBackgroundColor: palette.card,
      dialHandColor: palette.accent,
      dialTextColor: palette.textPrimary,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: palette.border, width: AppDimens.hairline),
        borderRadius: AppDimens.borderRadiusLg,
      ),
    ),

    // Navigation Bar (< 600 dp)
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.background,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      indicatorColor: palette.accentSoft,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final isSelected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: isSelected ? palette.accent : palette.textSecondary,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final isSelected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 11,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          color: isSelected ? palette.accent : palette.textSecondary,
        );
      }),
    ),

    // Navigation Rail (>= 600 dp)
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: palette.background,
      elevation: 0,
      indicatorColor: palette.accentSoft,
      selectedIconTheme: IconThemeData(color: palette.accent, size: 22),
      unselectedIconTheme: IconThemeData(
        color: palette.textSecondary,
        size: 22,
      ),
      selectedLabelTextStyle: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: palette.accent,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
    ),

    // Divider (1px hairline, inset 16)
    dividerTheme: DividerThemeData(
      color: palette.hairline,
      thickness: AppDimens.hairline,
      space: AppDimens.hairline,
      indent: 16,
      endIndent: 16,
    ),

    // Tooltip
    tooltipTheme: TooltipThemeData(
      decoration: ShapeDecoration(
        color: palette.textPrimary,
        shape: AppShapes.squircle(8),
      ),
      textStyle: textTokens.caption.copyWith(color: palette.background),
    ),

    // SnackBar (floating pill, textPrimary inverted surface, 14 radius)
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: palette.textPrimary,
      actionTextColor: palette.accent,
      elevation: 0,
      shape: AppShapes.snackbarShape,
      contentTextStyle: textTokens.body.copyWith(color: palette.background),
    ),
  );
}

// =============================================================================
// 5. THEME CONTROLLER & NOTIFIER
// =============================================================================

@immutable
class ThemeState {
  final ThemeMode mode;
  final AppAccent accent;

  const ThemeState({required this.mode, required this.accent});

  ThemeState copyWith({ThemeMode? mode, AppAccent? accent}) {
    return ThemeState(mode: mode ?? this.mode, accent: accent ?? this.accent);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeState &&
          runtimeType == other.runtimeType &&
          mode == other.mode &&
          accent == other.accent;

  @override
  int get hashCode => mode.hashCode ^ accent.hashCode;
}

class ThemeController extends Notifier<ThemeState> {
  static AppPalette currentPalette = AppPalette.light(AppAccent.iris);

  static void updateCurrentPalette(
    ThemeState state, [
    Brightness? platformBrightness,
  ]) {
    final isDark =
        state.mode == ThemeMode.dark ||
        (state.mode == ThemeMode.system &&
            platformBrightness == Brightness.dark);
    currentPalette = isDark
        ? AppPalette.dark(state.accent)
        : AppPalette.light(state.accent);
  }

  static void updateDesktopWindow(
    ThemeMode mode, [
    Brightness? platformBrightness,
  ]) {
    if (kIsWeb || !(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      return;
    }
    final isDark =
        mode == ThemeMode.dark ||
        (mode == ThemeMode.system && platformBrightness == Brightness.dark);
    try {
      windowManager.setBackgroundColor(
        isDark ? const Color(0xFF131211) : const Color(0xFFF6F4F1),
      );
      windowManager.setBrightness(isDark ? Brightness.dark : Brightness.light);
    } catch (_) {}
  }

  static const String keyMode = 'theme_mode';
  static const String keyAccent = 'theme_accent';
  static ThemeState? _cachedInitial;

  static void setInitialTheme(SharedPreferences prefs) {
    _cachedInitial = loadInitialTheme(prefs);
  }

  @override
  ThemeState build() {
    return _cachedInitial ?? loadInitialTheme();
  }

  static ThemeState loadInitialTheme([SharedPreferences? prefs]) {
    // Check --dart-define overrides first (for testing and build configs)
    const defineMode = String.fromEnvironment('THEME_MODE', defaultValue: '');
    const defineAccent = String.fromEnvironment(
      'THEME_ACCENT',
      defaultValue: '',
    );

    ThemeMode mode = ThemeMode.light;
    if (defineMode.isNotEmpty) {
      if (defineMode.toLowerCase() == 'dark') mode = ThemeMode.dark;
      if (defineMode.toLowerCase() == 'light') mode = ThemeMode.light;
      if (defineMode.toLowerCase() == 'system') mode = ThemeMode.system;
    } else if (prefs != null) {
      final savedMode = prefs.getString(keyMode);
      if (savedMode == 'dark') mode = ThemeMode.dark;
      if (savedMode == 'light') mode = ThemeMode.light;
      if (savedMode == 'system') mode = ThemeMode.system;
    }

    AppAccent accent = AppAccent.iris;
    if (defineAccent.isNotEmpty) {
      accent = AppAccent.fromId(defineAccent);
    } else if (prefs != null) {
      accent = AppAccent.fromId(prefs.getString(keyAccent));
    }

    return ThemeState(mode: mode, accent: accent);
  }

  Future<void> setThemeMode(ThemeMode newMode) async {
    state = state.copyWith(mode: newMode);
    final prefs = await SharedPreferences.getInstance();
    final modeStr = newMode == ThemeMode.dark
        ? 'dark'
        : (newMode == ThemeMode.light ? 'light' : 'system');
    await prefs.setString(keyMode, modeStr);
    _syncToCloud(modeStr, state.accent.id);
  }

  Future<void> setAccent(AppAccent newAccent) async {
    state = state.copyWith(accent: newAccent);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyAccent, newAccent.id);
    final modeStr = state.mode == ThemeMode.dark
        ? 'dark'
        : (state.mode == ThemeMode.light ? 'light' : 'system');
    _syncToCloud(modeStr, newAccent.id);
  }

  Future<void> _syncToCloud(String modeStr, String accentId) async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser != null) {
        await client.auth.updateUser(
          UserAttributes(
            data: {
              'theme_mode': modeStr,
              'theme_accent': accentId,
              'theme_updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          ),
        );
      }
    } catch (_) {
      // Best-effort; silent failure for offline use
    }
  }

  Future<void> syncFromCloudOnSignIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasLocalMode = prefs.containsKey(keyMode);
      final hasLocalAccent = prefs.containsKey(keyAccent);

      if (!hasLocalMode || !hasLocalAccent) {
        final client = Supabase.instance.client;
        final metadata = client.auth.currentUser?.userMetadata;
        if (metadata != null) {
          if (!hasLocalMode && metadata['theme_mode'] is String) {
            final mStr = metadata['theme_mode'] as String;
            ThemeMode? m;
            if (mStr == 'dark') m = ThemeMode.dark;
            if (mStr == 'light') m = ThemeMode.light;
            if (mStr == 'system') m = ThemeMode.system;
            if (m != null) {
              await prefs.setString(keyMode, mStr);
              state = state.copyWith(mode: m);
            }
          }
          if (!hasLocalAccent && metadata['theme_accent'] is String) {
            final a = AppAccent.fromId(metadata['theme_accent'] as String);
            await prefs.setString(keyAccent, a.id);
            state = state.copyWith(accent: a);
          }
        }
      }
    } catch (_) {
      // Silent failure
    }
  }
}

final themeControllerProvider = NotifierProvider<ThemeController, ThemeState>(
  () {
    return ThemeController();
  },
);

// =============================================================================
// 6. BACKWARDS COMPATIBILITY SHIM (AppColors & AppTheme)
// =============================================================================

/// Backwards compatibility tokens mapping to default monochrome wireframe.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF4F4F5);
  static const Color border = Color(0xFFE4E4E7);
  static const Color primaryText = Color(0xFF111111);
  static const Color secondaryText = Color(0xFF71717A);
  static const Color disabled = Color(0xFFA1A1AA);
  static const Color disabledText = Color(0xFFA1A1AA);
  static const Color progressFill = Color(0xFF111111);
  static const Color divider = Color(0xFFE4E4E7);
}

class AppTheme {
  AppTheme._();

  static const double maxRadius = 8.0;
  static final BorderRadius borderRadius8 = BorderRadius.circular(maxRadius);
  static const BorderSide borderSide1 = BorderSide(
    color: AppColors.border,
    width: 1.0,
  );

  static ThemeData get lightTheme =>
      buildTheme(Brightness.light, AppAccent.iris);
  static ThemeData get darkTheme => buildTheme(Brightness.dark, AppAccent.iris);
}
