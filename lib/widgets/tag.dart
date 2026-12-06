import 'package:flutter/material.dart';

import '../core/constants/theme.dart';
import '../core/design/shapes.dart';

/// Small tonal pill badge for categories, subjects, or status chips.
class Tag extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  const Tag({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.backgroundColor,
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = color ?? palette.textSecondary;
    final bg = backgroundColor ?? palette.fill;

    final Widget pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: bg,
        shape: borderColor != null
            ? StadiumBorder(
                side: BorderSide(color: borderColor!, width: 1.0),
              )
            : AppShapes.chipShape,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.micro.copyWith(color: fg, height: 1.2),
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: pill);
    }

    return pill;
  }
}
