import 'package:flutter/material.dart';

import '../../../core/constants/theme.dart';
import 'deck_cards/card_progress_ring.dart';

/// Universal frame and styling system for all wallet deck cards.
///
/// Ensures identical size, radius, padding, face recipe, border,
/// typography contrast, and interactive feedback.
class DeckCardFrame extends StatefulWidget {
  final Widget? headerLeading;
  final String? headerTitle;
  final String? headerSubtitle;
  final Widget? headerTrailing;
  final Widget? ring;
  final Widget? details;
  final Widget? customBody;
  final Widget? footer;
  final Color tintColor;
  final VoidCallback? onTap;
  final double parallaxDx;
  final String? semanticLabel;

  const DeckCardFrame({
    super.key,
    this.headerLeading,
    this.headerTitle,
    this.headerSubtitle,
    this.headerTrailing,
    this.ring,
    this.details,
    this.customBody,
    this.footer,
    required this.tintColor,
    this.onTap,
    this.parallaxDx = 0.0,
    this.semanticLabel,
  });

  @override
  State<DeckCardFrame> createState() => _DeckCardFrameState();
}

class _DeckCardFrameState extends State<DeckCardFrame> {
  bool _isHovered = false;
  bool _isPressed = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = palette.isDark;

    // Face style recipe:
    // face = cardRaised blended with tintColor (dark 14%, light 10%)
    // 1 px border = tintColor at 30%
    final tintAlpha = isDark ? 0.14 : 0.10;
    final cardBg = Color.alphaBlend(
      widget.tintColor.withValues(alpha: tintAlpha),
      palette.cardRaised,
    );
    final borderColor = widget.tintColor.withValues(alpha: 0.30);

    // Light parallax: ring and details shift up to 6 dp opposite to drag
    final parallaxOffset = -widget.parallaxDx.clamp(-6.0, 6.0);

    // Hover lift: translateY -2 dp on desktop
    final hoverOffset = _isHovered && !_isPressed ? -2.0 : 0.0;
    final scale = _isPressed ? 0.985 : 1.0;

    final Widget content = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24.0),
        border: Border.all(
          color: _focusNode.hasFocus ? palette.accent : borderColor,
          width: _focusNode.hasFocus ? 2.0 : 1.0,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: widget.tintColor.withValues(
                    alpha: _isHovered ? 0.12 : 0.06,
                  ),
                  blurRadius: _isHovered ? 16.0 : 10.0,
                  offset: Offset(0, _isHovered ? 6.0 : 4.0),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23.0),
        child: CustomPaint(
          painter: CardArcPatternPainter(arcColor: palette.textPrimary),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 1. Header Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (widget.headerLeading != null)
                      widget.headerLeading!
                    else if (widget.headerTitle != null)
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.headerTitle!,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                                letterSpacing: -0.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (widget.headerSubtitle != null)
                              Text(
                                widget.headerSubtitle!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textSecondary,
                                  height: 1.1,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    if (widget.headerTrailing != null) widget.headerTrailing!,
                  ],
                ),

                const SizedBox(height: 6.0),

                // 2. Body: Either (Ring + Details) OR customBody
                Expanded(
                  child: Transform.translate(
                    offset: Offset(parallaxOffset, 0),
                    child: widget.customBody ??
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // 104 dp Ring on the left
                            if (widget.ring != null)
                              SizedBox(
                                width: 104.0,
                                height: 104.0,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.center,
                                  child: widget.ring,
                                ),
                              ),
                            if (widget.ring != null && widget.details != null)
                              const SizedBox(width: 14.0),
                            // Details column filling remaining space
    if (widget.details != null)
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 240,
                                      ),
                                      child: widget.details,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                  ),
                ),

                // 3. Optional Footer Row
                if (widget.footer != null) ...[
                  const SizedBox(height: 6.0),
                  widget.footer!,
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return FocusableActionDetector(
      focusNode: _focusNode,
      onShowHoverHighlight: (h) => setState(() => _isHovered = h),
      mouseCursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: Semantics(
        label: widget.semanticLabel ?? widget.headerTitle,
        button: widget.onTap != null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: widget.onTap != null
              ? (_) => setState(() => _isPressed = true)
              : null,
          onTapUp: widget.onTap != null
              ? (_) => setState(() => _isPressed = false)
              : null,
          onTapCancel: widget.onTap != null
              ? () => setState(() => _isPressed = false)
              : null,
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            child: AnimatedSlide(
              offset: Offset(0, hoverOffset / 200.0),
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOutCubic,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
