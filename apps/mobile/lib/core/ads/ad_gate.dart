import 'package:oga/core/entitlements_scope.dart';
import 'package:oga/core/monetization.dart';
import 'package:flutter/widgets.dart';

/// Pure gate used by [shouldShowAds] and unit tests.
@visibleForTesting
bool shouldShowAdsForEntitlements({
  required bool billingLive,
  required bool allOn,
  required bool noAds,
}) => billingLive && !allOn && !noAds;

/// Whether inline AdMob placements should render for the current session.
///
/// Ads stay off while billing sandbox is not live, and when the household
/// already has active premium benefits or a no-ads entitlement.
/// The AdMob SDK opens the advertiser destination on tap.
bool shouldShowAds(BuildContext context) {
  final entitlements = MainShellEntitlementsScope.of(context);
  return shouldShowAdsForEntitlements(
    billingLive: MonetizationConfig.billingLive,
    allOn: entitlements.allOn,
    noAds: entitlements.noAds,
  );
}
