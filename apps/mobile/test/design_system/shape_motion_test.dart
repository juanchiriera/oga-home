import 'package:oga/design_system/motion.dart';
import 'package:oga/design_system/shape.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('M3Shape', () {
    test('exposes the 10-step corner scale', () {
      expect(M3Shape.none, 0);
      expect(M3Shape.extraSmall, 4);
      expect(M3Shape.small, 8);
      expect(M3Shape.medium, 12);
      expect(M3Shape.large, 16);
      expect(M3Shape.largeIncreased, 20);
      expect(M3Shape.extraLarge, 28);
      expect(M3Shape.extraLargeIncreased, 32);
      expect(M3Shape.extraExtraLarge, 48);
    });

    test('nested radius is outer minus padding', () {
      expect(M3Shape.nested(48, 14), 34);
      expect(M3Shape.nested(12, 16), 0);
    });
  });

  group('M3Motion', () {
    test('expressive spring web fallbacks match tokens.md', () {
      expect(M3Motion.fastSpatial.a, 0.42);
      expect(M3Motion.fastSpatial.b, 1.67);
      expect(M3Motion.fastSpatialDuration, const Duration(milliseconds: 350));
      expect(M3Motion.fastEffects.b, 0.94);
      expect(M3Motion.fastEffectsDuration, const Duration(milliseconds: 150));
      expect(M3Motion.defaultSpatialDuration, const Duration(milliseconds: 500));
    });
  });
}
