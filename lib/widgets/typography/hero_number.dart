import 'package:flutter/material.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/motion.dart';
import '../../core/constants/theme.dart';
import '../motion/count_up_text.dart';

/// Displays a large, light-weight hero metric with a small bold unit/currency
/// aligned to the alphabetic baseline, and an optional caption underneath.
///
/// Set [accent] to `true` on at most one hero number per screen.
class HeroNumber extends StatelessWidget {
  final String? value;
  final num? _countTo;
  final String Function(num)? _formatter;
  final Duration _duration;
  final String? unit;
  final String? label;
  final bool accent;
  final CrossAxisAlignment alignment;

  const HeroNumber(
    String this.value, {
    super.key,
    this.unit,
    this.label,
    this.accent = false,
    this.alignment = CrossAxisAlignment.start,
  })  : _countTo = null,
        _formatter = null,
        _duration = Motion.base;

  /// Animated variant backed by [CountUpText].
  const HeroNumber.countUp(
    num countTo, {
    super.key,
    String Function(num)? formatter,
    Duration duration = Motion.base,
    this.unit,
    this.label,
    this.accent = false,
    this.alignment = CrossAxisAlignment.start,
  })  : value = null,
        _countTo = countTo,
        // ignore: prefer_initializing_formals
        _formatter = formatter,
        // ignore: prefer_initializing_formals
        _duration = duration;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTokens = context.text;
    final numberColor = accent ? palette.accent : palette.textPrimary;

    final heroStyle = textTokens.hero.copyWith(
      color: numberColor,
      fontFeatures: AppTypography.tabularFigures,
    );

    final baseSize = heroStyle.fontSize ?? 44.0;
    final isRupee = unit == '₹';

    final unitStyle = heroStyle.copyWith(
      fontSize: isRupee ? baseSize * 0.55 : baseSize * 0.40,
      fontWeight: isRupee ? FontWeight.w600 : FontWeight.w700,
      letterSpacing: 0,
      color: isRupee ? numberColor : palette.textSecondary,
    );

    final Widget numberWidget = _countTo != null
        ? CountUpText(
            value: _countTo,
            style: heroStyle,
            formatter: _formatter,
            duration: _duration,
          )
        : Text(value ?? '', style: heroStyle);

    final rowAlignment = alignment == CrossAxisAlignment.center
        ? Alignment.center
        : (alignment == CrossAxisAlignment.end
            ? Alignment.centerRight
            : Alignment.centerLeft);

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: alignment,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: rowAlignment,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (unit != null && isRupee) ...[
                  Text(unit!, style: unitStyle),
                  const SizedBox(width: 2),
                ],
                numberWidget,
                if (unit != null && !isRupee) ...[
                  const SizedBox(width: AppDimens.space4),
                  Text(unit!, style: unitStyle),
                ],
              ],
            ),
          ),
          if (label != null) ...[
            const SizedBox(height: AppDimens.space4),
            Text(
              label!,
              style: textTokens.caption.copyWith(color: palette.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
