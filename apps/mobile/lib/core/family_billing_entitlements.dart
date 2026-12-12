/// Family billing benefits projected by the RevenueCat webhook.
class FamilyBillingBenefits {
  const FamilyBillingBenefits({
    required this.premiumActive,
    required this.noAds,
  });

  static const none = FamilyBillingBenefits(premiumActive: false, noAds: false);

  final bool premiumActive;
  final bool noAds;
}

const _premiumBillingStatuses = {'active', 'grace', 'billing_issue'};

/// Whether the household currently has paid premium benefits.
///
/// [current] is `families/{id}/billing/current`.
/// [entitlementsDoc] is `families/{id}/billing/entitlements`.
FamilyBillingBenefits familyBillingBenefitsFromDocs({
  Map<String, dynamic>? current,
  Map<String, dynamic>? entitlementsDoc,
}) {
  final status = (current?['status'] as String?)?.trim();
  final currentEntitlements = _stringList(current?['entitlements']);
  final entitlementFlags = entitlementsDoc?['entitlements'];
  final noAdsFlag =
      entitlementFlags is Map && entitlementFlags['no_ads'] == true;
  final premiumActive =
      _premiumBillingStatuses.contains(status) ||
      currentEntitlements.contains('premium');
  final noAds =
      premiumActive ||
      noAdsFlag ||
      currentEntitlements.contains('no_ads') ||
      currentEntitlements.contains('no-ads');
  return FamilyBillingBenefits(premiumActive: premiumActive, noAds: noAds);
}

List<String> _stringList(Object? value) {
  if (value is! List) {
    return const [];
  }
  return value
      .whereType<String>()
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();
}
