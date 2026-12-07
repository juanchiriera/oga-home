import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// M3 corner radius scale (10 steps). From M3 Expressive `tokens.md`.
abstract final class M3Shape {
  static const double none = 0;
  static const double extraSmall = 4;
  static const double small = 8;
  static const double medium = 12;
  static const double large = 16;
  static const double largeIncreased = 20;
  static const double extraLarge = 28;
  static const double extraLargeIncreased = 32;
  static const double extraExtraLarge = 48;

  /// Optical roundness: nested child radius = outer − padding.
  static double nested(double outerRadius, double padding) =>
      math.max(0, outerRadius - padding);

  static BorderRadius all(double radius) => BorderRadius.circular(radius);

  static BorderRadius top(double radius) =>
      BorderRadius.vertical(top: Radius.circular(radius));

  /// Filled text field: CornerExtraSmallTop (4dp top only).
  static const BorderRadius filledTextField = BorderRadius.only(
    topLeft: Radius.circular(extraSmall),
    topRight: Radius.circular(extraSmall),
  );
}
