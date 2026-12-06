import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_log.dart';

/// User-configurable animation preference.
enum MotionMode {
  full,
  reduced,
  system,
}

/// Notifier that manages and persists [MotionMode].
class MotionModeNotifier extends Notifier<MotionMode> {
  static const _key = 'motion_mode';

  @override
  MotionMode build() {
    _loadFromPrefs();
    return Motion.currentMode;
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString(_key);
      if (str != null) {
        final mode = MotionMode.values.firstWhere(
          (m) => m.name == str,
          orElse: () => MotionMode.full,
        );
        Motion.currentMode = mode;
        state = mode;
      }
    } catch (_) {
      // Fallback
    }
  }

  Future<void> setMode(MotionMode mode) async {
    state = mode;
    Motion.currentMode = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (_) {
      // Fallback
    }
  }
}

final motionModeProvider = NotifierProvider<MotionModeNotifier, MotionMode>(
  MotionModeNotifier.new,
);

/// Specification for a spring animation token.
@immutable
class SpringSpec {
  final double stiffness;
  final double dampingRatio;
  final Duration duration;

  const SpringSpec({
    required this.stiffness,
    required this.dampingRatio,
    required this.duration,
  });

  SpringDescription get description => SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: stiffness,
        ratio: dampingRatio,
      );

  SpringSimulation simulation({
    double start = 0.0,
    double end = 1.0,
    double velocity = 0.0,
  }) {
    return SpringSimulation(description, start, end, velocity);
  }

  SpringCurve get curve => SpringCurve(
        stiffness: stiffness,
        dampingRatio: dampingRatio,
        durationSeconds: duration.inMilliseconds / 1000.0,
      );
}

/// Standard spring tokens for Anchor.
class Springs {
  Springs._();

  /// Gentle spring for sheets, dialogs, and large transitions (~450 ms).
  static const SpringSpec gentle = SpringSpec(
    stiffness: 180.0,
    dampingRatio: 0.9,
    duration: Duration(milliseconds: 450),
  );

  /// Snappy spring for buttons, switches, segments, and chips (~300 ms).
  static const SpringSpec snappy = SpringSpec(
    stiffness: 300.0,
    dampingRatio: 0.85,
    duration: Duration(milliseconds: 300),
  );

  /// Bouncy spring — **Habits only** (~450 ms).
  static const SpringSpec bouncy = SpringSpec(
    stiffness: 260.0,
    dampingRatio: 0.65,
    duration: Duration(milliseconds: 450),
  );
}

/// A [Curve] backed by a physical [SpringSimulation].
class SpringCurve extends Curve {
  final double stiffness;
  final double dampingRatio;
  final double durationSeconds;
  late final SpringSimulation _sim;

  SpringCurve({
    this.stiffness = 300.0,
    this.dampingRatio = 0.85,
    this.durationSeconds = 0.30,
  }) : _sim = SpringSimulation(
          SpringDescription.withDampingRatio(
            mass: 1.0,
            stiffness: stiffness,
            ratio: dampingRatio,
          ),
          0.0,
          1.0,
          0.0,
        );

  @override
  double transformInternal(double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return _sim.x(t * durationSeconds);
  }
}

/// Helper widget for running imperative spring simulations cleanly.
class SpringBuilder extends StatefulWidget {
  final double target;
  final SpringSpec spring;
  final Widget Function(BuildContext context, double value, Widget? child)
      builder;
  final Widget? child;

  const SpringBuilder({
    super.key,
    required this.target,
    this.spring = Springs.snappy,
    required this.builder,
    this.child,
  });

  @override
  State<SpringBuilder> createState() => _SpringBuilderState();
}

class _SpringBuilderState extends State<SpringBuilder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.target,
    );
  }

  @override
  void didUpdateWidget(SpringBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.target != oldWidget.target) {
      if (Motion.reduced(context)) {
        _controller.animateTo(
          widget.target,
          duration: Motion.reducedFade,
          curve: Curves.linear,
        );
      } else {
        _controller.animateWith(
          widget.spring.simulation(
            start: _controller.value,
            end: widget.target,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) =>
          widget.builder(context, _controller.value, child),
      child: widget.child,
    );
  }
}

/// Motion tokens and curve definitions.
class Motion {
  Motion._();

  /// The active motion mode, synchronized with [motionModeProvider].
  static MotionMode currentMode = MotionMode.full;

  // Durations for fades and standard transitions
  static const Duration snap = Duration(milliseconds: 150);
  static const Duration reducedFade = Duration(milliseconds: 160);
  static const Duration tabCrossFade = Duration(milliseconds: 200);
  static const Duration base = Duration(milliseconds: 250);
  static const Duration moment = Duration(milliseconds: 400);
  static const Duration playful = Duration(milliseconds: 450);

  // Curves
  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutBack;

  /// Returns true if animations should be reduced or disabled for the given [context].
  static bool reduced(BuildContext context) {
    switch (currentMode) {
      case MotionMode.full:
        return false;
      case MotionMode.reduced:
        return true;
      case MotionMode.system:
        return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    }
  }

  /// Returns [d] normally, or [Duration.zero] when reduced motion is active.
  static Duration duration(BuildContext context, Duration d) {
    if (reduced(context)) {
      return Duration.zero;
    }
    return d;
  }

  /// Returns [spring.duration] normally, or [reducedFade] (160ms) in reduced mode.
  static Duration springDuration(BuildContext context, SpringSpec spring) {
    if (reduced(context)) {
      return reducedFade;
    }
    return spring.duration;
  }

  /// Returns [spring.curve] normally, or [Curves.linear] in reduced mode.
  static Curve springCurve(BuildContext context, SpringSpec spring) {
    if (reduced(context)) {
      return Curves.linear;
    }
    return spring.curve;
  }

  /// Animates [controller] with [spring] normally, or a 160ms linear fade in reduced mode.
  static TickerFuture animateSpring(
    BuildContext context,
    AnimationController controller, {
    required SpringSpec spring,
    required double target,
    double? from,
  }) {
    final start = from ?? controller.value;
    if (reduced(context)) {
      return controller.animateTo(
        target,
        duration: reducedFade,
        curve: Curves.linear,
      );
    }
    return controller.animateWith(
      spring.simulation(start: start, end: target),
    );
  }

  /// Logs the startup value of MediaQuery.disableAnimations and the active motion mode.
  static void logStartup(BuildContext context) {
    final sysDisable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    AppLog.d(
      'Motion startup: system disableAnimations=$sysDisable (Windows "Animation effects"), active mode=$currentMode',
    );
  }
}
