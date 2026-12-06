import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/motion.dart';
import '../../../core/constants/theme.dart';
import '../../../core/utils/haptics.dart';
import '../../../providers/expenses_providers.dart';
import 'deck_cards/categories_card.dart';
import 'deck_cards/credit_card.dart';
import 'deck_cards/goal_card.dart';
import 'deck_cards/this_month_card.dart';
import 'deck_cards/today_card.dart';
import 'wallet_deck_physics.dart';

class WalletDeck extends ConsumerStatefulWidget {
  const WalletDeck({super.key});

  @override
  ConsumerState<WalletDeck> createState() => _WalletDeckState();
}

enum _TransitionDirection {
  none,
  forward, // both swipe directions move forward to next card
  backward, // chevron <, Left arrow, or earlier dot reverse to previous card
}

class _WalletDeckState extends ConsumerState<WalletDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  final FocusNode _focusNode = FocusNode();

  // Generic order list of length N: order[0] is front card.
  List<int> _order = [0, 1, 2, 3, 4];
  int _lastTotalCards = 5;

  // Transition state: progress p in 0.0..1.0
  double _p = 0.0;
  _TransitionDirection _direction = _TransitionDirection.none;
  int _dragSign = -1; // -1: exit left, +1: exit right

  bool _isDragging = false;
  double _dragStartX = 0.0;
  double _currentDx = 0.0;
  double _panDx = 0.0;
  double _panVelocityX = 0.0;
  Duration? _lastPanTimestamp;
  bool _isHovered = false;
  DateTime _lastWheelTime = DateTime.fromMillisecondsSinceEpoch(0);
  int _queuedStepsRemaining = 0;
  _TransitionDirection _queuedDirection = _TransitionDirection.none;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController.unbounded(vsync: this);
    _animController.addListener(_onAnimTick);
  }

  @override
  void dispose() {
    _animController.removeListener(_onAnimTick);
    _animController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onAnimTick() {
    final val = _animController.value;
    setState(() {
      _p = val.clamp(0.0, 1.0);
    });
  }

  void _finishTransition() {
    _animController.stop();
    final total = _order.length;
    if (total <= 1) return;

    setState(() {
      if (_direction == _TransitionDirection.forward) {
        _order = [..._order.sublist(1), _order.first];
      } else if (_direction == _TransitionDirection.backward) {
        _order = [_order.last, ..._order.sublist(0, total - 1)];
      }
      _p = 0.0;
      _direction = _TransitionDirection.none;
      _currentDx = 0.0;
    });

    ref.read(walletDeckIndexProvider.notifier).setIndex(_order.first);
    Haptics.light();

    // Continue queued dot-jump steps if any remain
    if (_queuedStepsRemaining > 0 && mounted) {
      _queuedStepsRemaining--;
      final dir = _queuedDirection;
      _triggerStep(dir, sign: -1, customDurationMs: 220);
    } else {
      _queuedDirection = _TransitionDirection.none;
    }
  }

  void _syncOrderWithProvider(int totalCards, int activeIndex) {
    if (_lastTotalCards != totalCards || !_order.contains(activeIndex)) {
      _order = List.generate(totalCards, (i) => (activeIndex + i) % totalCards);
      _lastTotalCards = totalCards;
      _p = 0.0;
      _direction = _TransitionDirection.none;
      _queuedStepsRemaining = 0;
    } else if (_direction == _TransitionDirection.none &&
        !_isDragging &&
        _order.first != activeIndex) {
      final idx = _order.indexOf(activeIndex);
      if (idx != -1) {
        _order = [..._order.sublist(idx), ..._order.sublist(0, idx)];
      }
    }
  }

  void _onDragStart(DragStartDetails details, double deckWidth) {
    if (_order.length <= 1) return;
    _queuedStepsRemaining = 0;
    _animController.stop();
    final tMax = WalletDeckPhysics.maxTravel(deckWidth);
    // Interruptible mid-flight grab when sliding out in Phase 1
    if (_direction == _TransitionDirection.forward && _p > 0.0 && _p < 0.5) {
      final currentX = _dragSign * tMax * (_p / 0.5);
      _currentDx = currentX;
      _dragStartX = details.localPosition.dx - currentX;
    } else {
      _currentDx = 0.0;
      _dragStartX = details.localPosition.dx;
      _direction = _TransitionDirection.none;
      _p = 0.0;
    }
    _isDragging = true;
  }

  void _onDragUpdate(DragUpdateDetails details, double deckWidth) {
    if (!_isDragging || _order.length <= 1) return;
    final tMax = WalletDeckPhysics.maxTravel(deckWidth);
    final rawDx = details.localPosition.dx - _dragStartX;
    _updateDragByDx(rawDx, deckWidth, tMax);
  }

  void _updateDragByDx(double rawDx, double deckWidth, double tMax) {
    _currentDx = rawDx.clamp(-tMax, tMax);
    if (_currentDx.abs() > 1.0) {
      final sign = _currentDx < 0 ? -1 : 1;
      final pVal = WalletDeckPhysics.computeDragProgress(_currentDx, deckWidth);
      setState(() {
        // Both swipe directions advance forward to the next card
        _direction = _TransitionDirection.forward;
        _dragSign = sign;
        _p = pVal;
      });
    } else if (_direction != _TransitionDirection.none) {
      setState(() {
        _p = 0.0;
      });
    }
  }

  void _onDragEnd(DragEndDetails details, double deckWidth) {
    if (!_isDragging) return;
    _isDragging = false;

    final velocityX = details.velocity.pixelsPerSecond.dx;
    _finishDragGesture(velocityX: velocityX, deckWidth: deckWidth);
  }

  void _finishDragGesture({
    required double velocityX,
    required double deckWidth,
  }) {
    final isCommitted = WalletDeckPhysics.shouldCommitDrag(
      dx: _currentDx,
      velocityX: velocityX,
      deckWidth: deckWidth,
    );

    if (isCommitted && _order.length > 1) {
      if (_currentDx.abs() < 2.0 && velocityX.abs() >= 600.0) {
        _dragSign = velocityX < 0 ? -1 : 1;
      }
      _direction = _TransitionDirection.forward;
      _animateProgressTo(1.0, curve: Curves.easeOutCubic, durationMs: 320);
    } else {
      _animateProgressTo(0.0, curve: Curves.easeOutCubic, durationMs: 240);
    }
  }

  void _animateProgressTo(
    double target, {
    required Curve curve,
    required int durationMs,
  }) {
    final reduced = Motion.reduced(context);
    final actualDuration = Duration(milliseconds: reduced ? 160 : durationMs);
    final actualCurve = reduced ? Curves.easeOutQuad : curve;

    _animController.stop();
    _animController.value = _p;
    _animController
        .animateTo(
          target,
          duration: actualDuration,
          curve: actualCurve,
        )
        .then((_) {
          if (!mounted) return;
          if (target >= 1.0) {
            _finishTransition();
          } else {
            setState(() {
              _p = 0.0;
              _direction = _TransitionDirection.none;
              _currentDx = 0.0;
            });
          }
        });
  }

  void _triggerStep(
    _TransitionDirection dir, {
    int sign = -1,
    int? customDurationMs,
  }) {
    if (_order.length <= 1) return;
    if (_animController.isAnimating || _isDragging) return;
    setState(() {
      _direction = dir;
      _dragSign = sign;
      _p = 0.0;
    });

    _animateProgressTo(
      1.0,
      curve: Curves.easeInOutCubic,
      durationMs: customDurationMs ?? 340,
    );
  }

  void _nextCard({int sign = -1}) {
    _queuedStepsRemaining = 0;
    _triggerStep(_TransitionDirection.forward, sign: sign);
  }

  void _prevCard({int sign = -1}) {
    _queuedStepsRemaining = 0;
    _triggerStep(_TransitionDirection.backward, sign: sign);
  }

  void _jumpToTarget(int targetIndex, int totalCards) {
    if (totalCards <= 1 || _order.first == targetIndex) return;
    if (_animController.isAnimating || _isDragging) return;

    final fwdSteps = _order.indexOf(targetIndex);
    if (fwdSteps == -1) return;
    final bwdSteps = totalCards - fwdSteps;

    if (fwdSteps <= bwdSteps) {
      final totalSteps = math.min(fwdSteps, 3);
      _queuedDirection = _TransitionDirection.forward;
      _queuedStepsRemaining = totalSteps - 1;
      _triggerStep(
        _TransitionDirection.forward,
        sign: -1,
        customDurationMs: totalSteps > 1 ? 220 : 340,
      );
    } else {
      final totalSteps = math.min(bwdSteps, 3);
      _queuedDirection = _TransitionDirection.backward;
      _queuedStepsRemaining = totalSteps - 1;
      _triggerStep(
        _TransitionDirection.backward,
        sign: -1,
        customDurationMs: totalSteps > 1 ? 220 : 340,
      );
    }
  }

  void _onPointerScroll(PointerScrollEvent event) {
    if (_order.length <= 1) return;
    if (event.scrollDelta.dx.abs() > 15) {
      final now = DateTime.now();
      if (now.difference(_lastWheelTime).inMilliseconds < 350) return;
      _lastWheelTime = now;

      // Both scroll directions advance forward to the next card
      final sign = event.scrollDelta.dx > 0 ? -1 : 1;
      _nextCard(sign: sign);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isCurrent = ref.watch(isCurrentMonthSelectedProvider);
    final totalCards = isCurrent ? 5 : 3;
    final rawIndex = ref.watch(walletDeckIndexProvider);
    final activeIndex = rawIndex % totalCards;

    _syncOrderWithProvider(totalCards, activeIndex);

    final isDesktop = defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux ||
        kIsWeb;

    return FocusableActionDetector(
      focusNode: _focusNode,
      onShowHoverHighlight: (h) => setState(() => _isHovered = h),
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): const _PrevIntent(),
        const SingleActivator(LogicalKeyboardKey.arrowRight): const _NextIntent(),
      },
      actions: {
        _PrevIntent: CallbackAction<_PrevIntent>(onInvoke: (_) => _prevCard()),
        _NextIntent: CallbackAction<_NextIntent>(onInvoke: (_) => _nextCard()),
      },
      child: Semantics(
        container: true,
        label: 'Wallet deck, card ${_order.first + 1} of $totalCards',
        onIncrease: _nextCard,
        onDecrease: _prevCard,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = constraints.maxWidth;
            final deckWidth = math.min(availableWidth, 440.0);

            // Aspect ratio 1.586 : 1, clamped 190 to 240 dp
            final cardHeight = (deckWidth / 1.586).clamp(190.0, 240.0);
            final totalDeckHeight = cardHeight + 28.0; // 28 dp peek area

            return Center(
              child: SizedBox(
                width: deckWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Deck Stack Container wrapped in ClipRect + RepaintBoundary
                    SizedBox(
                      width: deckWidth,
                      height: totalDeckHeight,
                      child: ClipRect(
                        child: RepaintBoundary(
                          child: Listener(
                            onPointerSignal: (signal) {
                              if (signal is PointerScrollEvent) {
                                _onPointerScroll(signal);
                              }
                            },
                            onPointerPanZoomStart: (event) {
                              if (_order.length <= 1) return;
                              _queuedStepsRemaining = 0;
                              _animController.stop();
                              _panDx = 0.0;
                              _panVelocityX = 0.0;
                              _lastPanTimestamp = event.timeStamp;
                              _currentDx = 0.0;
                              _isDragging = true;
                            },
                            onPointerPanZoomUpdate: (event) {
                              if (!_isDragging || _order.length <= 1) return;
                              _panDx += event.panDelta.dx;
                              if (_lastPanTimestamp != null) {
                                final dtUs = (event.timeStamp - _lastPanTimestamp!)
                                    .inMicroseconds;
                                if (dtUs > 0) {
                                  _panVelocityX =
                                      event.panDelta.dx / (dtUs / 1000000.0);
                                }
                              }
                              _lastPanTimestamp = event.timeStamp;
                              final tMax = WalletDeckPhysics.maxTravel(deckWidth);
                              _updateDragByDx(_panDx, deckWidth, tMax);
                            },
                            onPointerPanZoomEnd: (_) {
                              if (!_isDragging) return;
                              _isDragging = false;
                              _finishDragGesture(
                                velocityX: _panVelocityX,
                                deckWidth: deckWidth,
                              );
                            },
                            child: RawGestureDetector(
                              behavior: HitTestBehavior.opaque,
                              gestures: {
                                HorizontalDragGestureRecognizer:
                                    GestureRecognizerFactoryWithHandlers<
                                        HorizontalDragGestureRecognizer>(
                                  () => HorizontalDragGestureRecognizer(
                                    supportedDevices: {
                                      PointerDeviceKind.touch,
                                      PointerDeviceKind.mouse,
                                      PointerDeviceKind.stylus,
                                      PointerDeviceKind.trackpad,
                                    },
                                  ),
                                  (recognizer) {
                                    recognizer.onStart =
                                        (d) => _onDragStart(d, deckWidth);
                                    recognizer.onUpdate =
                                        (d) => _onDragUpdate(d, deckWidth);
                                    recognizer.onEnd =
                                        (d) => _onDragEnd(d, deckWidth);
                                  },
                                ),
                              },
                              child: MouseRegion(
                                cursor: _isDragging
                                    ? SystemMouseCursors.grabbing
                                    : SystemMouseCursors.grab,
                                child: Stack(
                                  clipBehavior: Clip.hardEdge,
                                  alignment: Alignment.topCenter,
                                  children: _buildChoreography(
                                    deckWidth: deckWidth,
                                    cardHeight: cardHeight,
                                    palette: palette,
                                    isCurrent: isCurrent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12.0),

                    // Chevrons and dots row: ‹ ● ● ● ● ● ›
                    _buildDotsAndChevronsRow(
                      totalCards: totalCards,
                      activeIndex: _order.first,
                      palette: palette,
                      showChevrons: isDesktop || _isHovered,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildChoreography({
    required double deckWidth,
    required double cardHeight,
    required AppPalette palette,
    required bool isCurrent,
  }) {
    final List<DeckCardTransform> transforms;
    if (_direction == _TransitionDirection.none || _p == 0.0) {
      transforms = WalletDeckPhysics.computeRestingStack(_order);
    } else if (_direction == _TransitionDirection.forward) {
      transforms = WalletDeckPhysics.computeForwardTransition(
        order: _order,
        p: _p,
        sign: _dragSign,
        deckWidth: deckWidth,
      );
    } else {
      transforms = WalletDeckPhysics.computeBackwardTransition(
        order: _order,
        progress: _p,
        sign: _dragSign,
        deckWidth: deckWidth,
      );
    }

    return transforms
        .map(
          (t) => _buildSlotWidget(
            transform: t,
            deckWidth: deckWidth,
            cardHeight: cardHeight,
            palette: palette,
            isCurrent: isCurrent,
          ),
        )
        .toList();
  }

  Widget _buildSlotWidget({
    required DeckCardTransform transform,
    required double deckWidth,
    required double cardHeight,
    required AppPalette palette,
    required bool isCurrent,
  }) {
    return Positioned(
      top: 0,
      left: 0,
      width: deckWidth,
      height: cardHeight,
      child: Transform.translate(
        offset: Offset(transform.dx, transform.dy),
        child: Transform.scale(
          scale: transform.scale,
          alignment: Alignment.topCenter,
          child: Stack(
            children: [
              _buildCardByIndex(
                transform.cardIndex,
                isCurrent,
                transform.parallaxDx,
              ),
              if (transform.scrimAlpha > 0.01)
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24.0),
                    child: Container(
                      color: palette.background.withValues(
                        alpha: transform.scrimAlpha.clamp(0.0, 1.0),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardByIndex(int index, bool isCurrent, double parallaxDx) {
    if (!isCurrent) {
      switch (index) {
        case 0:
          return ThisMonthCard(parallaxDx: parallaxDx);
        case 1:
          return CreditCard(parallaxDx: parallaxDx);
        case 2:
        default:
          return CategoriesCard(parallaxDx: parallaxDx);
      }
    }
    switch (index) {
      case 0:
        return ThisMonthCard(parallaxDx: parallaxDx);
      case 1:
        return TodayCard(parallaxDx: parallaxDx);
      case 2:
        return CreditCard(parallaxDx: parallaxDx);
      case 3:
        return CategoriesCard(parallaxDx: parallaxDx);
      case 4:
      default:
        return GoalCard(parallaxDx: parallaxDx);
    }
  }

  Widget _buildDotsAndChevronsRow({
    required int totalCards,
    required int activeIndex,
    required AppPalette palette,
    required bool showChevrons,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Left chevron
        if (showChevrons && totalCards > 1)
          IconButton(
            key: const Key('wallet_deck_prev_button'),
            icon: const Icon(Icons.chevron_left, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: 'Previous card',
            color: palette.textSecondary,
            onPressed: _prevCard,
          )
        else
          const SizedBox(width: 32),

        const SizedBox(width: 8),

        // Dots
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(totalCards, (i) {
            final isDotActive = i == activeIndex;
            return GestureDetector(
              key: Key('wallet_deck_dot_$i'),
              onTap: () => _jumpToTarget(i, totalCards),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 8.0),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  width: isDotActive ? 18.0 : 6.0,
                  height: 6.0,
                  decoration: BoxDecoration(
                    color: isDotActive ? palette.accent : palette.border,
                    borderRadius: BorderRadius.circular(3.0),
                  ),
                ),
              ),
            );
          }),
        ),

        const SizedBox(width: 8),

        // Right chevron
        if (showChevrons && totalCards > 1)
          IconButton(
            key: const Key('wallet_deck_next_button'),
            icon: const Icon(Icons.chevron_right, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: 'Next card',
            color: palette.textSecondary,
            onPressed: _nextCard,
          )
        else
          const SizedBox(width: 32),
      ],
    );
  }
}

class _PrevIntent extends Intent {
  const _PrevIntent();
}

class _NextIntent extends Intent {
  const _NextIntent();
}
