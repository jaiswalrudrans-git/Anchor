import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../../core/constants/motion.dart';

/// Single progress ring with sweep animation and bounded center text.
class CardProgressRing extends StatefulWidget {
  final double progress; // 0.0 to 1.0
  final double size;
  final double strokeWidth;
  final Color trackColor;
  final Color progressColor;
  final Widget? centerChild;
  final String? semanticLabel;
  final bool animateOnMount;

  const CardProgressRing({
    super.key,
    required this.progress,
    this.size = 104.0,
    this.strokeWidth = 10.0,
    required this.trackColor,
    required this.progressColor,
    this.centerChild,
    this.semanticLabel,
    this.animateOnMount = true,
  });

  @override
  State<CardProgressRing> createState() => _CardProgressRingState();
}

class _CardProgressRingState extends State<CardProgressRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  double _lastProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _lastProgress = widget.progress;
    if (widget.animateOnMount) {
      _controller.forward(from: 0.0);
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(CardProgressRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      _lastProgress = oldWidget.progress;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final innerDiameter = widget.size - (2 * widget.strokeWidth);
    final centerBoxSize = innerDiameter * 0.70;
    final reduceMotion = Motion.reduced(context);

    return Semantics(
      label: widget.semanticLabel,
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _animation,
                builder: (context, _) {
                  final progressVal = reduceMotion
                      ? widget.progress.clamp(0.0, 1.0)
                      : (_lastProgress +
                              (widget.progress - _lastProgress) *
                                  _animation.value)
                          .clamp(0.0, 1.0);

                  return CustomPaint(
                    size: Size(widget.size, widget.size),
                    painter: _SingleRingPainter(
                      progress: progressVal,
                      trackColor: widget.trackColor,
                      progressColor: widget.progressColor,
                      strokeWidth: widget.strokeWidth,
                    ),
                  );
                },
              ),
              if (widget.centerChild != null)
                SizedBox(
                  width: centerBoxSize,
                  height: centerBoxSize,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: widget.centerChild,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SingleRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  const _SingleRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final progressPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final sweepAngle = 2 * math.pi * progress;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_SingleRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Two-segment ring for This Month and Today cards:
/// - Spent arc starts at 12 o'clock and runs clockwise (in `dataSpent`)
/// - Left arc fills the remaining portion (in `dataLeft` or `dataCaution`)
/// - 4 degree gap between segments, round caps, stroke 12
/// - Over-budget: entire ring is `dataSpent`
class TwoSegmentProgressRing extends StatefulWidget {
  final double spentRatio; // 0.0 to 1.0+
  final double size;
  final double strokeWidth;
  final Color spentColor;
  final Color leftColor;
  final Color trackColor;
  final bool isOverBudget;
  final Widget? centerChild;
  final String? semanticLabel;

  const TwoSegmentProgressRing({
    super.key,
    required this.spentRatio,
    this.size = 104.0,
    this.strokeWidth = 12.0,
    required this.spentColor,
    required this.leftColor,
    required this.trackColor,
    this.isOverBudget = false,
    this.centerChild,
    this.semanticLabel,
  });

  @override
  State<TwoSegmentProgressRing> createState() => _TwoSegmentProgressRingState();
}

class _TwoSegmentProgressRingState extends State<TwoSegmentProgressRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _spentAnim;
  late Animation<double> _leftAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );

    // Staggered: spent starts at 0..500ms, left starts at 60ms..560ms
    _spentAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.88, curve: Curves.easeOutCubic),
    );
    _leftAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.12, 1.0, curve: Curves.easeOutCubic),
    );

    _controller.forward();
  }

  @override
  void didUpdateWidget(TwoSegmentProgressRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spentRatio != widget.spentRatio ||
        oldWidget.isOverBudget != widget.isOverBudget) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final innerDiameter = widget.size - (2 * widget.strokeWidth);
    final centerBoxSize = innerDiameter * 0.70;
    final reduceMotion = Motion.reduced(context);

    return Semantics(
      label: widget.semanticLabel,
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final sMult = reduceMotion ? 1.0 : _spentAnim.value;
                  final lMult = reduceMotion ? 1.0 : _leftAnim.value;

                  return CustomPaint(
                    size: Size(widget.size, widget.size),
                    painter: _TwoSegmentPainter(
                      spentRatio: widget.spentRatio,
                      spentMultiplier: sMult,
                      leftMultiplier: lMult,
                      spentColor: widget.spentColor,
                      leftColor: widget.leftColor,
                      trackColor: widget.trackColor,
                      isOverBudget: widget.isOverBudget,
                      strokeWidth: widget.strokeWidth,
                    ),
                  );
                },
              ),
              if (widget.centerChild != null)
                SizedBox(
                  width: centerBoxSize,
                  height: centerBoxSize,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: widget.centerChild,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TwoSegmentPainter extends CustomPainter {
  final double spentRatio;
  final double spentMultiplier;
  final double leftMultiplier;
  final Color spentColor;
  final Color leftColor;
  final Color trackColor;
  final bool isOverBudget;
  final double strokeWidth;

  const _TwoSegmentPainter({
    required this.spentRatio,
    required this.spentMultiplier,
    required this.leftMultiplier,
    required this.spentColor,
    required this.leftColor,
    required this.trackColor,
    required this.isOverBudget,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Track
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (isOverBudget || spentRatio >= 1.0) {
      // Over budget: whole ring spent
      final p = Paint()
        ..color = spentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * spentMultiplier,
        false,
        p,
      );
      return;
    }

    if (spentRatio <= 0.0) {
      // Nothing spent: whole ring left
      final p = Paint()
        ..color = leftColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * leftMultiplier,
        false,
        p,
      );
      return;
    }

    // Two segments with 4 deg gap (2 deg on each side of boundary)
    const gapDeg = 4.0;
    const gapRad = gapDeg * math.pi / 180.0;
    const totalRad = 2 * math.pi;

    final rawSpentSpan = totalRad * spentRatio.clamp(0.0, 1.0);
    final rawLeftSpan = totalRad - rawSpentSpan;

    // Apply gap if both segments have enough room
    final spentSpan = math.max(0.0, (rawSpentSpan - gapRad) * spentMultiplier);
    final leftSpan = math.max(0.0, (rawLeftSpan - gapRad) * leftMultiplier);

    // Start at 12 o'clock (-pi/2) with half-gap offset
    const spentStart = -math.pi / 2 + (gapRad / 2);
    final leftStart = spentStart + rawSpentSpan;

    final spentPaint = Paint()
      ..color = spentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final leftPaint = Paint()
      ..color = leftColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    if (spentSpan > 0.01) {
      canvas.drawArc(rect, spentStart, spentSpan, false, spentPaint);
    }
    if (leftSpan > 0.01) {
      canvas.drawArc(rect, leftStart, leftSpan, false, leftPaint);
    }
  }

  @override
  bool shouldRepaint(_TwoSegmentPainter oldDelegate) {
    return oldDelegate.spentRatio != spentRatio ||
        oldDelegate.spentMultiplier != spentMultiplier ||
        oldDelegate.leftMultiplier != leftMultiplier ||
        oldDelegate.spentColor != spentColor ||
        oldDelegate.leftColor != leftColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.isOverBudget != isOverBudget ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Dashed gold ring for empty "Dream buy" goal card.
class DashedProgressRing extends StatelessWidget {
  final double size;
  final double strokeWidth;
  final Color color;
  final Widget? centerChild;

  const DashedProgressRing({
    super.key,
    this.size = 104.0,
    this.strokeWidth = 2.0,
    required this.color,
    this.centerChild,
  });

  @override
  Widget build(BuildContext context) {
    final innerDiameter = size - (2 * strokeWidth);
    final centerBoxSize = innerDiameter * 0.70;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _DashedCirclePainter(
              color: color,
              strokeWidth: strokeWidth,
            ),
          ),
          if (centerChild != null)
            SizedBox(
              width: centerBoxSize,
              height: centerBoxSize,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: centerChild,
              ),
            ),
        ],
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _DashedCirclePainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    const dashCount = 20;
    const sweep = (2 * math.pi) / dashCount;
    const dash = sweep * 0.55;

    for (var i = 0; i < dashCount; i++) {
      final startAngle = i * sweep;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        dash,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// Subtle background arc pattern at 5% opacity across all cards.
class CardArcPatternPainter extends CustomPainter {
  final Color arcColor;

  const CardArcPatternPainter({required this.arcColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = arcColor.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final center = Offset(size.width * 1.05, size.height * -0.05);
    canvas.drawCircle(center, size.height * 0.85, paint);
    canvas.drawCircle(center, size.height * 1.25, paint);
  }

  @override
  bool shouldRepaint(CardArcPatternPainter oldDelegate) =>
      oldDelegate.arcColor != arcColor;
}
