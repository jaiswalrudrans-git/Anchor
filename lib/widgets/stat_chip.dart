import 'package:flutter/material.dart';

import '../core/constants/dimens.dart';
import '../core/constants/theme.dart';
import '../core/design/shapes.dart';

/// Compact metric card displaying an icon, prominent value, and description label.
class StatChip extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color? iconColor;
  final VoidCallback? onTap;

  const StatChip({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.iconColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final Widget content = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.space12,
        vertical: AppDimens.space8,
      ),
      decoration: ShapeDecoration(
        color: palette.fill,
        shape: AppShapes.tileShape,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: AppDimens.iconMd,
            color: iconColor ?? palette.accent,
          ),
          const SizedBox(width: AppDimens.space8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: context.text.bodyStrong.copyWith(
                  fontFeatures: AppTypography.tabularFigures,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                label,
                style: context.text.micro.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: AppShapes.tileRadius,
        child: content,
      );
    }

    return content;
  }
}
