import 'package:flutter/material.dart';

import '../core/constants/dimens.dart';
import '../core/constants/theme.dart';
import '../core/design/shapes.dart';
import 'motion/pressable_scale.dart';

/// Surface elevation variant for [AppCard].
enum AppCardVariant {
  /// Top-level card: `palette.card`, squircle 24, `shadowSoft` in light mode.
  standard,

  /// Nested row/tile inside a card: `palette.fill`, squircle 20, no shadow.
  tonal,

  /// Floating/elevated surface: `palette.cardRaised`, squircle 24, `shadowPop` in light mode.
  raised,
}

/// Standard borderless squircle card surface across Anchor.
class AppCard extends StatelessWidget {
  final Widget? child;
  final Widget? header;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final AppCardVariant variant;

  const AppCard({
    super.key,
    this.child,
    this.header,
    this.trailing,
    this.padding = const EdgeInsets.all(AppDimens.space20),
    this.margin,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.variant = AppCardVariant.standard,
  });

  /// Tonal nested card (`palette.fill`, squircle 20, no shadow).
  const AppCard.tonal({
    super.key,
    this.child,
    this.header,
    this.trailing,
    this.padding = const EdgeInsets.all(AppDimens.space16),
    this.margin,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
  }) : variant = AppCardVariant.tonal;

  /// Raised floating card (`palette.cardRaised`, squircle 24, `shadowPop`).
  const AppCard.raised({
    super.key,
    this.child,
    this.header,
    this.trailing,
    this.padding = const EdgeInsets.all(AppDimens.space20),
    this.margin,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
  }) : variant = AppCardVariant.raised;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final Color resolvedColor = switch (variant) {
      AppCardVariant.standard => backgroundColor ?? palette.card,
      AppCardVariant.tonal => backgroundColor ?? palette.fill,
      AppCardVariant.raised => backgroundColor ?? palette.cardRaised,
    };

    final double radius = variant == AppCardVariant.tonal
        ? AppShapes.tonal
        : AppShapes.card;

    final List<BoxShadow> shadows = switch (variant) {
      AppCardVariant.standard => palette.shadowSoft,
      AppCardVariant.tonal => const [],
      AppCardVariant.raised => palette.shadowPop,
    };

    final Widget content = (header == null && trailing == null)
        ? (child ?? const SizedBox.shrink())
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (header != null) Expanded(child: header!),
                  ?trailing,
                ],
              ),
              if (child != null) ...[
                const SizedBox(height: AppDimens.space12),
                child!,
              ],
            ],
          );

    final Widget cardBody = Container(
      margin: margin,
      padding: padding,
      decoration: ShapeDecoration(
        color: resolvedColor,
        shadows: shadows,
        shape: AppShapes.squircle(
          radius,
          side: borderColor != null
              ? BorderSide(color: borderColor!, width: AppDimens.hairline)
              : BorderSide.none,
        ),
      ),
      child: content,
    );

    if (onTap != null) {
      return RepaintBoundary(
        child: PressableScale(onTap: onTap, child: cardBody),
      );
    }

    return cardBody;
  }
}
