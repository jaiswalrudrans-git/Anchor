import 'package:flutter/material.dart';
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

/// Motion tokens and curve definitions.
class Motion {
  Motion._();

  /// The active motion mode, synchronized with [motionModeProvider].
  static MotionMode currentMode = MotionMode.full;

  // Durations
  static const Duration snap = Duration(milliseconds: 150);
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

  /// Logs the startup value of MediaQuery.disableAnimations and the active motion mode.
  static void logStartup(BuildContext context) {
    final sysDisable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    AppLog.d(
      'Motion startup: system disableAnimations=$sysDisable (Windows "Animation effects"), active mode=$currentMode',
    );
  }
}
