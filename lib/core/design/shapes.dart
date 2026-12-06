import 'package:flutter/material.dart';

/// Continuous squircle shape tokens for Anchor.
///
/// Uses Flutter 3.47's native [RoundedSuperellipseBorder] (continuous Apple-like
/// superellipse corners).
class AppShapes {
  AppShapes._();

  // Radius tokens (dp)
  static const double card = 24.0;
  static const double tonal = 20.0;
  static const double sheet = 28.0;
  static const double dialog = 28.0;
  static const double tile = 16.0;
  static const double input = 16.0;
  static const double thumb = 14.0;
  static const double snackbar = 14.0;

  // BorderRadius helpers
  static final BorderRadius cardRadius = BorderRadius.circular(card);
  static final BorderRadius tonalRadius = BorderRadius.circular(tonal);
  static const BorderRadius sheetRadius = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
  static final BorderRadius dialogRadius = BorderRadius.circular(dialog);
  static final BorderRadius tileRadius = BorderRadius.circular(tile);
  static final BorderRadius inputRadius = BorderRadius.circular(input);
  static final BorderRadius thumbRadius = BorderRadius.circular(thumb);
  static final BorderRadius snackbarRadius = BorderRadius.circular(snackbar);

  /// Returns a [RoundedSuperellipseBorder] with uniform corner radius [r].
  static OutlinedBorder squircle(
    double r, {
    BorderSide side = BorderSide.none,
  }) {
    return RoundedSuperellipseBorder(
      side: side,
      borderRadius: BorderRadius.circular(r),
    );
  }

  /// Returns a [RoundedSuperellipseBorder] with top-only corner radius [r].
  static OutlinedBorder squircleTop(
    double r, {
    BorderSide side = BorderSide.none,
  }) {
    return RoundedSuperellipseBorder(
      side: side,
      borderRadius: BorderRadius.vertical(top: Radius.circular(r)),
    );
  }

  /// Prebuilt shapes for standard components.
  static OutlinedBorder get cardShape => squircle(card);
  static OutlinedBorder get tonalShape => squircle(tonal);
  static OutlinedBorder get sheetShape => squircleTop(sheet);
  static OutlinedBorder get dialogShape => squircle(dialog);
  static OutlinedBorder get tileShape => squircle(tile);
  static OutlinedBorder get inputShape => squircle(input);
  static OutlinedBorder get thumbShape => squircle(thumb);
  static OutlinedBorder get snackbarShape => squircle(snackbar);
  static const OutlinedBorder chipShape = StadiumBorder();
  static const OutlinedBorder buttonShape = StadiumBorder();
}
