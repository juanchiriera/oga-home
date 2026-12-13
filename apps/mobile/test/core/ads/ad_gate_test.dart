import 'package:flutter_test/flutter_test.dart';
import 'package:oga/core/ads/ad_gate.dart';

void main() {
  group('shouldShowAdsForEntitlements', () {
    test('hides ads when billing is not live', () {
      expect(
        shouldShowAdsForEntitlements(
          billingLive: false,
          allOn: false,
          noAds: false,
        ),
        isFalse,
      );
    });

    test('shows ads for free users when billing is live', () {
      expect(
        shouldShowAdsForEntitlements(
          billingLive: true,
          allOn: false,
          noAds: false,
        ),
        isTrue,
      );
    });

    test('hides ads for premium (allOn)', () {
      expect(
        shouldShowAdsForEntitlements(
          billingLive: true,
          allOn: true,
          noAds: false,
        ),
        isFalse,
      );
    });

    test('hides ads for no-ads entitlement', () {
      expect(
        shouldShowAdsForEntitlements(
          billingLive: true,
          allOn: false,
          noAds: true,
        ),
        isFalse,
      );
    });
  });
}
