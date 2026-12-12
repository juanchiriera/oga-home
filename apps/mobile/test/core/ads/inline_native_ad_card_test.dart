import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oga/core/ads/inline_native_ad_card.dart';

void main() {
  group('adCardIntersectsViewport', () {
    const viewport = Rect.fromLTWH(0, 0, 400, 800);

    test('is true when the card is fully on screen', () {
      expect(
        adCardIntersectsViewport(
          cardRect: const Rect.fromLTWH(16, 120, 360, 266),
          viewportRect: viewport,
        ),
        isTrue,
      );
    });

    test('is true when the card is only partly on screen', () {
      expect(
        adCardIntersectsViewport(
          cardRect: const Rect.fromLTWH(16, 720, 360, 266),
          viewportRect: viewport,
        ),
        isTrue,
      );
    });

    test('is false when the card has scrolled above the viewport', () {
      expect(
        adCardIntersectsViewport(
          cardRect: const Rect.fromLTWH(16, -320, 360, 266),
          viewportRect: viewport,
        ),
        isFalse,
      );
    });

    test('is false when the card is fully below the viewport', () {
      expect(
        adCardIntersectsViewport(
          cardRect: const Rect.fromLTWH(16, 860, 360, 266),
          viewportRect: viewport,
        ),
        isFalse,
      );
    });
  });
}
