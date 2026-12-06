import 'package:flutter/material.dart';

import '../../core/constants/dimens.dart';
import '../../core/constants/motion.dart';
import '../../core/constants/theme.dart';
import '../../core/design/app_icons.dart';
import '../../core/design/shapes.dart';
import '../motion/pressable_scale.dart';

const double _kCompactPlusSize = 56.0;

/// Quick Add button used across phone dock, compact rail, and full sidebar.
/// Key: `quick_add_button`.
/// - Compact dock (< 600 dp): 56 dp round accent button beside the floating dock.
/// - Compact rail (600–899 dp): 48 dp round button centered under brand glyph.
/// - Full sidebar (>= 900 dp): full-width accent pill (height 44),
///   with 'Add' label and trailing 'Ctrl N' hint chip in `micro`.
class QuickAddButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool isOpen;
  final bool isExtended;
  final bool isFullWidth;
  final double size;

  const QuickAddButton({
    super.key,
    required this.onPressed,
    this.isOpen = false,
    this.isExtended = false,
    this.isFullWidth = false,
    this.size = _kCompactPlusSize,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduced = Motion.reduced(context);
    final isSidebar = isFullWidth || isExtended;
    final isRail = !isSidebar && size <= AppDimens.railAddButtonSize;
    final rotationDuration = reduced ? Duration.zero : Springs.snappy.duration;
    final rotationCurve = Springs.snappy.curve;

    return Semantics(
      label: 'Quick add',
      button: true,
      child: Tooltip(
        message: isSidebar || isRail ? 'Quick add (Ctrl+N)' : 'Quick add',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: PressableScale(
            onTap: onPressed,
            targetScale: 0.96,
            child: Container(
              key: const Key('quick_add_button'),
              height: isSidebar ? AppDimens.sidebarAddButtonHeight : size,
              width: isSidebar ? double.infinity : size,
              padding: isSidebar
                  ? const EdgeInsets.symmetric(horizontal: 16.0)
                  : EdgeInsets.zero,
              decoration: ShapeDecoration(
                color: palette.accent,
                shape: isSidebar ? AppShapes.buttonShape : const CircleBorder(),
                shadows: (isSidebar || isRail || palette.isDark)
                    ? null
                    : [
                        BoxShadow(
                          color: palette.accent.withValues(alpha: 0.22),
                          blurRadius: 10.0,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: isSidebar
                  ? Row(
                      children: [
                        AnimatedRotation(
                          turns: isOpen ? 0.125 : 0.0,
                          duration: rotationDuration,
                          curve: rotationCurve,
                          child: Icon(
                            AppIcons.add,
                            size: AppIcons.size20,
                            color: palette.onAccent,
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        Text(
                          'Add',
                          style: context.text.label.copyWith(
                            fontSize: 14.0,
                            color: palette.onAccent,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7.0,
                            vertical: 2.0,
                          ),
                          decoration: ShapeDecoration(
                            color: palette.onAccent.withValues(alpha: 0.16),
                            shape: AppShapes.chipShape,
                          ),
                          child: Text(
                            'Ctrl N',
                            style: context.text.micro.copyWith(
                              color: palette.onAccent.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Center(
                      child: AnimatedRotation(
                        turns: isOpen ? 0.125 : 0.0,
                        duration: rotationDuration,
                        curve: rotationCurve,
                        child: Icon(
                          AppIcons.add,
                          size: isRail ? AppIcons.size22 : AppIcons.size24,
                          color: palette.onAccent,
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
