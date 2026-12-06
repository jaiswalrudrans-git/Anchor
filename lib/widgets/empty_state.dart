import 'package:flutter/material.dart';

import '../core/constants/theme.dart';
import '../core/design/app_icons.dart';
import '../core/design/shapes.dart';

/// Polished empty state placeholder widget.
/// Features an icon within an accentSoft squircle, headline, body message, and optional CTA action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({
    super.key,
    this.icon = AppIcons.empty,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: ShapeDecoration(
                color: palette.accentSoft,
                shape: AppShapes.tileShape,
              ),
              child: Icon(icon, size: AppIcons.size24, color: palette.accent),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.text.headline,
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: context.text.body.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
