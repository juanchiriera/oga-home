import 'package:oga/core/flavor.dart';
import 'package:flutter/foundation.dart';

/// Inline AdMob placements used across the app.
enum InlineAdPlacement {
  homeAfterGreeting,
}

/// AdMob app / unit IDs.
///
/// Defaults to Google's public test IDs. Override per flavor/platform with
/// `--dart-define=ADMOB_ANDROID_APP_ID=...`,
/// `--dart-define=ADMOB_IOS_APP_ID=...`, or
/// `--dart-define=ADMOB_<PLATFORM>_<FLAVOR>_HOME_INLINE_AD_UNIT_ID=...`.
class AdMobConfig {
  AdMobConfig._();

  static const _androidTestAppId = 'ca-app-pub-3940256099942544~3347511713';
  static const _iosTestAppId = 'ca-app-pub-3940256099942544~1458002511';

  static const _androidTestBannerAdUnit =
      'ca-app-pub-3940256099942544/6300978111';
  static const _iosTestBannerAdUnit = 'ca-app-pub-3940256099942544/2934735716';

  static String get androidAppId => const String.fromEnvironment(
        'ADMOB_ANDROID_APP_ID',
        defaultValue: _androidTestAppId,
      );

  static String get iosAppId => const String.fromEnvironment(
        'ADMOB_IOS_APP_ID',
        defaultValue: _iosTestAppId,
      );

  static String adUnitIdForPlacement(InlineAdPlacement placement) {
    final flavor = AppFlavor.fromEnvironment();
    final envPrefix =
        '${defaultTargetPlatform.name.toUpperCase()}_${flavor.name.toUpperCase()}';
    final key = switch (placement) {
      InlineAdPlacement.homeAfterGreeting => 'HOME_INLINE',
    };
    final fromEnv = String.fromEnvironment(
      'ADMOB_${envPrefix}_${key}_AD_UNIT_ID',
      defaultValue: '',
    );
    if (fromEnv.isNotEmpty) {
      return fromEnv;
    }
    return defaultTargetPlatform == TargetPlatform.iOS
        ? _iosTestBannerAdUnit
        : _androidTestBannerAdUnit;
  }
}
