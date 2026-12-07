import 'package:flutter/animation.dart';

/// Expressive motion scheme approximations for Flutter.
///
/// From M3: Flutter has no motion physics system (`platforms.md`). Curves and
/// durations below are the sanctioned spring→cubic-bezier web fallback table
/// from `tokens.md` (Expressive scheme).
abstract final class M3Motion {
  // --- Expressive spatial (moves / scales / morphs; may overshoot) ---

  /// cubic-bezier(0.42, 1.67, 0.21, 0.90) · 350ms
  static const Cubic fastSpatial = Cubic(0.42, 1.67, 0.21, 0.90);
  static const Duration fastSpatialDuration = Duration(milliseconds: 350);

  /// cubic-bezier(0.38, 1.21, 0.22, 1.00) · 500ms
  static const Cubic defaultSpatial = Cubic(0.38, 1.21, 0.22, 1.00);
  static const Duration defaultSpatialDuration = Duration(milliseconds: 500);

  /// cubic-bezier(0.39, 1.29, 0.35, 0.98) · 650ms
  static const Cubic slowSpatial = Cubic(0.39, 1.29, 0.35, 0.98);
  static const Duration slowSpatialDuration = Duration(milliseconds: 650);

  // --- Expressive effects (color / opacity; damping 1.0, no overshoot) ---

  /// cubic-bezier(0.31, 0.94, 0.34, 1.00) · 150ms
  static const Cubic fastEffects = Cubic(0.31, 0.94, 0.34, 1.00);
  static const Duration fastEffectsDuration = Duration(milliseconds: 150);

  /// cubic-bezier(0.34, 0.80, 0.34, 1.00) · 200ms
  static const Cubic defaultEffects = Cubic(0.34, 0.80, 0.34, 1.00);
  static const Duration defaultEffectsDuration = Duration(milliseconds: 200);

  /// cubic-bezier(0.34, 0.88, 0.34, 1.00) · 300ms
  static const Cubic slowEffects = Cubic(0.34, 0.88, 0.34, 1.00);
  static const Duration slowEffectsDuration = Duration(milliseconds: 300);
}
