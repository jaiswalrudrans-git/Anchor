import 'dart:ui' show lerpDouble;

/// Transform state for a single card layer inside the WalletDeck stack.
class DeckCardTransform {
  final int cardIndex;
  final double dx;
  final double dy;
  final double scale;
  final double rotation; // Always 0.0 (straight-line slide, no tilt)
  final double scrimAlpha;
  final double parallaxDx;
  final bool isMovingCard;

  const DeckCardTransform({
    required this.cardIndex,
    required this.dx,
    required this.dy,
    required this.scale,
    this.rotation = 0.0,
    required this.scrimAlpha,
    this.parallaxDx = 0.0,
    this.isMovingCard = false,
  });
}

/// Pure choreography calculator for the generic N-card WalletDeck.
class WalletDeckPhysics {
  WalletDeckPhysics._();

  static const double travelFactor = 0.55;
  static const double commitTravelFraction = 0.30;
  static const double commitVelocityThreshold = 600.0;

  static double maxTravel(double deckWidth) => travelFactor * deckWidth;

  static double slotScale(int slot) {
    if (slot <= 0) return 1.0;
    if (slot == 1) return 0.95;
    return 0.90;
  }

  static double slotDy(int slot) {
    if (slot <= 0) return 0.0;
    if (slot == 1) return 14.0;
    return 28.0;
  }

  static double slotScrim(int slot) {
    if (slot <= 0) return 0.0;
    if (slot == 1) return 0.12;
    if (slot == 2) return 0.22;
    return 0.30;
  }

  /// Linear drag progress `p` in `0.0 .. 0.5` from horizontal displacement `dx`.
  /// Works symmetrically for positive and negative drags.
  static double computeDragProgress(double dx, double deckWidth) {
    final t = maxTravel(deckWidth);
    if (t <= 0) return 0.0;
    final clampedX = dx.clamp(-t, t);
    return (clampedX.abs() / (2.0 * t)).clamp(0.0, 0.5);
  }

  /// True if the drag should commit to the next card on pointer release.
  /// Commits when `|x| >= 0.30 * T` or `|velocityX| >= 600 dp/s`.
  static bool shouldCommitDrag({
    required double dx,
    required double velocityX,
    required double deckWidth,
  }) {
    final t = maxTravel(deckWidth);
    if (t <= 0) return false;
    final clampedX = dx.clamp(-t, t);
    return clampedX.abs() >= commitTravelFraction * t ||
        velocityX.abs() >= commitVelocityThreshold;
  }

  /// Resting transforms for [order] (returned in bottom-to-top paint order).
  static List<DeckCardTransform> computeRestingStack(List<int> order) {
    final layers = <DeckCardTransform>[];
    for (int slot = order.length - 1; slot >= 0; slot--) {
      layers.add(
        DeckCardTransform(
          cardIndex: order[slot],
          dx: 0.0,
          dy: slotDy(slot),
          scale: slotScale(slot),
          rotation: 0.0,
          scrimAlpha: slotScrim(slot),
          parallaxDx: 0.0,
          isMovingCard: false,
        ),
      );
    }
    return layers;
  }

  /// Two-phase straight-line forward transition (order[0] -> back slot):
  /// - Phase 1 (`p in [0, 0.5)`): `x = sign * T * (p / 0.5)`, `y = 0`, `scale = 1`, `rotation = 0`,
  ///   moving card painted ON TOP of the stack.
  /// - At `p == 0.5`: paint order swaps (moving card goes UNDER).
  /// - Phase 2 (`p in [0.5, 1.0]`): `x` returns linearly from `sign * T` to `0`,
  ///   while `y`, `scale`, and `scrimAlpha` interpolate linearly to the last slot.
  /// Returns layers in bottom-to-top paint order.
  static List<DeckCardTransform> computeForwardTransition({
    required List<int> order,
    required double p,
    required int sign,
    required double deckWidth,
  }) {
    if (order.length <= 1) {
      return computeRestingStack(order);
    }

    final clampedP = p.clamp(0.0, 1.0);
    if (clampedP == 0.0) {
      return computeRestingStack(order);
    }

    final tMax = maxTravel(deckWidth);
    final dirSign = sign < 0 ? -1 : 1;
    final lastSlot = order.length - 1;
    final endScale = slotScale(lastSlot);
    final endDy = slotDy(lastSlot);
    final endScrim = slotScrim(lastSlot);

    final double dxA;
    final double dyA;
    final double scaleA;
    final double scrimA;

    if (clampedP < 0.5) {
      final frac = clampedP / 0.5;
      dxA = dirSign * tMax * frac;
      dyA = 0.0;
      scaleA = 1.0;
      scrimA = 0.0;
    } else {
      final frac = (clampedP - 0.5) / 0.5;
      dxA = dirSign * tMax * (1.0 - frac);
      dyA = lerpDouble(0.0, endDy, frac)!;
      scaleA = lerpDouble(1.0, endScale, frac)!;
      scrimA = lerpDouble(0.0, endScrim, frac)!;
    }

    final movingCard = DeckCardTransform(
      cardIndex: order[0],
      dx: dxA,
      dy: dyA,
      scale: scaleA,
      rotation: 0.0,
      scrimAlpha: scrimA,
      parallaxDx: dxA,
      isMovingCard: true,
    );

    // Remaining cards advance linearly from slot i -> slot (i - 1)
    final backgroundLayers = <DeckCardTransform>[];
    for (int i = order.length - 1; i >= 1; i--) {
      backgroundLayers.add(
        DeckCardTransform(
          cardIndex: order[i],
          dx: 0.0,
          dy: lerpDouble(slotDy(i), slotDy(i - 1), clampedP)!,
          scale: lerpDouble(slotScale(i), slotScale(i - 1), clampedP)!,
          rotation: 0.0,
          scrimAlpha: lerpDouble(slotScrim(i), slotScrim(i - 1), clampedP)!,
          parallaxDx: 0.0,
          isMovingCard: false,
        ),
      );
    }

    // Paint order swaps cleanly at p == 0.5
    if (clampedP < 0.5) {
      return [...backgroundLayers, movingCard];
    } else {
      return [movingCard, ...backgroundLayers];
    }
  }

  /// Exact reverse transition for moving to the previous card (`progress in [0, 1]`).
  /// Evaluates [computeForwardTransition] on the rotated-previous order at `p = 1.0 - progress`.
  static List<DeckCardTransform> computeBackwardTransition({
    required List<int> order,
    required double progress,
    int sign = -1,
    required double deckWidth,
  }) {
    if (order.length <= 1) {
      return computeRestingStack(order);
    }
    final clamped = progress.clamp(0.0, 1.0);
    if (clamped == 0.0) {
      return computeRestingStack(order);
    }
    final prevOrder = [
      order.last,
      ...order.sublist(0, order.length - 1),
    ];
    if (clamped >= 1.0) {
      return computeRestingStack(prevOrder);
    }
    return computeForwardTransition(
      order: prevOrder,
      p: 1.0 - clamped,
      sign: sign,
      deckWidth: deckWidth,
    );
  }
}
