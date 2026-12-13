import 'package:flutter_test/flutter_test.dart';
import 'package:oga/core/family_billing_entitlements.dart';

void main() {
  group('familyBillingBenefitsFromDocs', () {
    test('treats active family billing as premium and no-ads', () {
      final benefits = familyBillingBenefitsFromDocs(
        current: {
          'status': 'active',
          'entitlements': ['premium'],
        },
      );
      expect(benefits.premiumActive, isTrue);
      expect(benefits.noAds, isTrue);
    });

    test('treats grace and billing_issue as active premium benefits', () {
      expect(
        familyBillingBenefitsFromDocs(
          current: {'status': 'grace'},
        ).premiumActive,
        isTrue,
      );
      expect(
        familyBillingBenefitsFromDocs(
          current: {'status': 'billing_issue'},
        ).premiumActive,
        isTrue,
      );
    });

    test('hides ads when the family no_ads flag is set', () {
      final benefits = familyBillingBenefitsFromDocs(
        current: {'status': 'free'},
        entitlementsDoc: {
          'entitlements': {'no_ads': true},
        },
      );
      expect(benefits.premiumActive, isFalse);
      expect(benefits.noAds, isTrue);
    });

    test('keeps ads for a free household', () {
      final benefits = familyBillingBenefitsFromDocs(
        current: {'status': 'free', 'entitlements': <String>[]},
        entitlementsDoc: {
          'entitlements': {'invites': true, 'no_ads': false},
        },
      );
      expect(benefits.premiumActive, isFalse);
      expect(benefits.noAds, isFalse);
    });
  });
}
